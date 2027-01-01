import '../../../core/network/member_api.dart';
import '../domain/room_data.dart';
import '../domain/room_visibility.dart';
import 'room_layout_store.dart';

class RoomRepository {
  RoomRepository(this.api);
  final MemberApi api;

  Future<Map<String, dynamic>> me({MemberApiSession? session}) async =>
      Map<String, dynamic>.from(
        await _request('GET', '/api/v1/members/me', session: session) as Map,
      );

  Future<dynamic> _request(
    String method,
    String path, {
    Object? data,
    MemberApiSession? session,
  }) => session == null
      ? api.request(method, path, data: data)
      : session.request(method, path, data: data);

  Future<List<Map<String, dynamic>>> list(
    String path, {
    MemberApiSession? session,
  }) async => (await _request('GET', path, session: session) as List)
      .map((e) => Map<String, dynamic>.from(e as Map))
      .toList();

  Future<RoomData?> load({int? memberId, MemberApiSession? session}) async {
    final rooms = await list('/api/v1/rooms', session: session);
    if (rooms.isEmpty) return null;
    final room = rooms.first;
    final id = (room['id'] as num).toInt();
    final floorId = await _firstFloorId(id, session: session);
    final furniture = await _floorFurniture(id, floorId, session: session);
    final tags = await list('/api/v1/rooms/$id/tags', session: session);
    return RoomData(
      id: id,
      floorId: floorId,
      visibility: RoomVisibility.parse(room['visibility'] as String),
      furniture: memberId == null
          ? furniture
          : await RoomLayoutStore(
              memberId,
              id,
              floorId,
            ).restore(RoomFurniture.withYardBox(furniture)),
      tags: tags,
    );
  }

  Future<List<RoomFurniture>> furnitureForRoom(
    int id, {
    int floorNumber = 1,
    MemberApiSession? session,
  }) async {
    final floorId = await _floorId(id, floorNumber, session: session);
    return _floorFurniture(id, floorId, session: session);
  }

  Future<List<RoomFurniture>> _floorFurniture(
    int id,
    int floorId, {
    MemberApiSession? session,
  }) async {
    final path = '/api/v1/rooms/$id/floors/$floorId/furniture';
    final furniture = await list(path, session: session);
    return furniture.map(RoomFurniture.fromJson).toList();
  }

  Future<int> _firstFloorId(int id, {MemberApiSession? session}) =>
      _floorId(id, 1, session: session);

  /// 층 번호(1, 2)를 서버가 내려준 실제 floorId로 바꾼다.
  Future<int> _floorId(
    int id,
    int floorNumber, {
    MemberApiSession? session,
  }) async {
    final floors = await list('/api/v1/rooms/$id/floors', session: session);
    final floor = floors
        .where((e) => e['floorNumber'] == floorNumber)
        .firstOrNull;
    if (floor == null) {
      throw MemberApiException(
        'FLOOR_MISSING',
        '방의 $floorNumber층 정보를 찾지 못했어요.',
      );
    }
    return (floor['id'] as num).toInt();
  }

  Future<void> saveEdits(
    int memberId,
    RoomData original,
    List<RoomFurniture> draft, {
    required MemberApiSession session,
  }) async {
    final before = {for (final item in original.furniture) item.typeId: item};
    final changes = <int, Map<String, dynamic>>{};
    RoomFurniture? box;
    for (final item in draft) {
      final previous = before[item.typeId];
      if (previous == null) throw _outdated;
      final delta = <String, dynamic>{
        if (previous.hidden != item.hidden) 'hidden': item.hidden,
      };
      if (item.localPose != null) {
        final position = {
          ...item.localPose!.values['position'] as Map<String, double>,
          if (!item.isLocalBox)
            if (previous.scene['position'] case {'y': final num y}) 'y': y,
        };
        final rotation = item.localPose!.values['rotationQuaternion'];
        if (!_same('position', previous.scene['position'], position)) {
          delta['position'] = position;
        }
        if (!_same(
          'rotationQuaternion',
          previous.scene['rotationQuaternion'],
          rotation,
        )) {
          delta['rotationQuaternion'] = rotation;
        }
      }
      if (delta.isEmpty) continue;
      if (item.isLocalBox) {
        box = item;
      } else {
        changes[item.typeId] = delta;
      }
    }

    if (changes.isNotEmpty) {
      var needsPut = false;
      // The server requires all active types. Preserve unedited fields from
      // this read. A server-side revision is still needed for an atomic check.
      final latest = await _floorFurniture(
        original.id,
        original.floorId,
        session: session,
      );
      if (!latest
          .map((item) => item.typeId)
          .toSet()
          .containsAll(changes.keys)) {
        throw _outdated;
      }
      final rows = <Map<String, dynamic>>[];
      for (final item in latest) {
        final row = _putRow(item);
        final delta = changes[item.typeId];
        if (delta != null) {
          final previous = before[item.typeId]!;
          for (final entry in delta.entries) {
            final field = entry.key;
            final current = item.scene[field];
            if (_same(field, current, entry.value)) continue;
            if (!_same(field, current, previous.scene[field]) ||
                (field != 'hidden' &&
                    item.scene['variantId'] != previous.scene['variantId'])) {
              throw _outdated;
            }
            row[field] = entry.value;
            needsPut = true;
          }
        }
        rows.add(row);
      }
      if (needsPut) {
        await _putFurniture(original.id, original.floorId, rows, session);
      }
    }
    if (box != null) {
      try {
        await session.ensureActive();
        await RoomLayoutStore(
          memberId,
          original.id,
          original.floorId,
        ).save([box]);
      } catch (_) {
        // Reaching this point means all requested server edits either
        // already matched the latest state or were accepted by the PUT.
        throw LocalBoxSaveException(serverSaved: changes.isNotEmpty);
      }
    }
  }

  static const _outdated = MemberApiException(
    'ROOM_EDIT_OUTDATED',
    '다른 곳에서 가구 정보가 바뀌었어요. 방 편집을 다시 열고 시도해 주세요.',
  );

  static bool _same(String field, Object? a, Object? b) {
    if (field == 'hidden' || a is! Map || b is! Map) return a == b;
    final axes = field == 'position'
        ? const ['x', 'y', 'z']
        : const ['x', 'y', 'z', 'w'];
    bool matches(int sign) => axes.every((axis) {
      final x = a[axis], y = b[axis];
      return x is num && y is num && (x - sign * y).abs() < 0.00001;
    });
    return matches(1) || (field == 'rotationQuaternion' && matches(-1));
  }

  static Map<String, dynamic> _putRow(RoomFurniture item) => {
    'furnitureTypeId': item.typeId,
    'variantId': item.scene['variantId'] as int,
    'hidden': item.hidden,
  };

  Future<void> updateFurniture(
    int roomId,
    List<RoomFurniture> furniture, {
    int? floorId,
    required MemberApiSession session,
  }) async {
    final floor = floorId ?? await _firstFloorId(roomId, session: session);
    await _putFurniture(roomId, floor, [
      for (final item in furniture)
        if (!item.isLocalBox) _putRow(item),
    ], session);
  }

  Future<void> _putFurniture(
    int roomId,
    int floorId,
    List<Map<String, dynamic>> rows,
    MemberApiSession session,
  ) async {
    final path = '/api/v1/rooms/$roomId/floors/$floorId/furniture';
    await _request('PUT', path, data: {'furniture': rows}, session: session);
  }

  Future<int> create({MemberApiSession? session}) async {
    final body = await _request(
      'POST',
      '/api/v1/members/onboarding',
      session: session,
    );
    return (body['roomId'] as num).toInt();
  }
}

class LocalBoxSaveException implements Exception {
  const LocalBoxSaveException({required this.serverSaved});
  final bool serverSaved;
}
