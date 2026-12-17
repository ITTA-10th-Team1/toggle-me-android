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

  Future<RoomData?> load({int? memberId}) async {
    final rooms = await list('/api/v1/rooms');
    if (rooms.isEmpty) return null;
    final room = rooms.first;
    final id = (room['id'] as num).toInt();
    final floorId = await _firstFloorId(id);
    final furniture = await _floorFurniture(id, floorId);
    final tags = await list('/api/v1/rooms/$id/tags');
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
    MemberApiSession? session,
  }) async {
    final floorId = await _firstFloorId(id, session: session);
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

  Future<int> _firstFloorId(int id, {MemberApiSession? session}) async {
    final floors = await list('/api/v1/rooms/$id/floors', session: session);
    final floor = floors.where((e) => e['floorNumber'] == 1).firstOrNull;
    if (floor == null) {
      throw const MemberApiException('FLOOR_MISSING', '방의 1층 정보를 찾지 못했어요.');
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
    if (draft.any(
      (item) =>
          !item.isLocalBox &&
          (item.hidden != before[item.typeId]?.hidden ||
              item.localPose != null),
    )) {
      await updateFurniture(
        original.id,
        draft,
        floorId: original.floorId,
        original: before,
        session: session,
      );
    }
    if (draft.any(
      (item) =>
          item.isLocalBox &&
          (item.localPose != before[item.typeId]?.localPose ||
              item.hidden != before[item.typeId]?.hidden),
    )) {
      await session.ensureActive();
      await RoomLayoutStore(
        memberId,
        original.id,
        original.floorId,
      ).save(draft);
    }
  }

  Future<void> updateFurniture(
    int roomId,
    List<RoomFurniture> furniture, {
    int? floorId,
    Map<int, RoomFurniture> original = const {},
    required MemberApiSession session,
  }) async {
    final floor = floorId ?? await _firstFloorId(roomId, session: session);
    final path = '/api/v1/rooms/$roomId/floors/$floor/furniture';
    await _request(
      'PUT',
      path,
      data: {
        'furniture': [
          for (final item in furniture)
            if (!item.isLocalBox)
              {
                'furnitureTypeId': item.typeId,
                'variantId': item.scene['variantId'] as int,
                'hidden': item.hidden,
                if (item.localPose case final pose?) ...{
                  'position': {
                    ...pose.values['position'] as Map<String, double>,
                    // The backend requires the original Y. Older GLB
                    // defaults can render at a slightly different height.
                    if (original[item.typeId]?.scene['position'] case {
                      'y': final num y,
                    })
                      'y': y,
                  },
                  'rotationQuaternion': pose.values['rotationQuaternion'],
                },
              },
        ],
      },
      session: session,
    );
  }

  Future<int> create(List<int> variants, {MemberApiSession? session}) async {
    final body = await _request(
      'POST',
      '/api/v1/members/onboarding',
      data: {'furnitureVariantIds': variants},
      session: session,
    );
    return (body['roomId'] as num).toInt();
  }
}
