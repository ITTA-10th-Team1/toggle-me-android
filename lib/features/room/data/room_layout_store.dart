import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/room_data.dart';

/// Only the fallback box lacks a server row. Registered furniture always
/// uses the latest server placement, including edits made on another device.
class RoomLayoutStore {
  const RoomLayoutStore(this.memberId, this.roomId, this.floorId);
  final int memberId;
  final int roomId;
  final int floorId;

  String get _key => 'room.layout.v1.$memberId.$roomId.$floorId';
  String _design(RoomFurniture item) =>
      '${item.typeId}:${item.scene['variantId']}:${item.scene['objectNodeName']}';

  Future<List<RoomFurniture>> restore(List<RoomFurniture> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // SharedPreferences updates its in-memory cache before a write completes.
      await prefs.reload();
      final raw = prefs.getString(_key);
      if (raw == null) return items;
      final poses = jsonDecode(raw);
      if (poses is! Map) return items;
      return [
        for (final item in items)
          if (item.isLocalBox)
            item.copyWith(
              pose: RoomPose.parse(poses[_design(item)]),
              hidden: poses['boxHidden'] == true,
            )
          else
            item,
      ];
    } catch (_) {
      // A missing or unreadable local layout must never block the main room.
      return items;
    }
  }

  Future<void> save(List<RoomFurniture> items) async {
    final box = items.where((item) => item.isLocalBox).firstOrNull;
    if (box == null) return;
    final prefs = await SharedPreferences.getInstance();
    // Keep the pre-server layout record intact for any future migration.
    Map<String, dynamic> previous = {};
    try {
      final raw = prefs.getString(_key);
      if (raw != null) {
        final data = jsonDecode(raw);
        if (data is Map<String, dynamic>) previous = data;
      }
    } on FormatException {
      // Replace unreadable data with the current local box.
    }
    previous['boxHidden'] = box.hidden;
    if (box.localPose case final pose?) previous[_design(box)] = pose.values;
    if (!await prefs.setString(_key, jsonEncode(previous))) {
      throw StateError('Could not persist room layout');
    }
  }
}
