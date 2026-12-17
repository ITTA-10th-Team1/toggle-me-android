import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toggle_me/features/room/data/room_layout_store.dart';
import 'package:toggle_me/features/room/domain/room_data.dart';
import 'package:toggle_me/features/room/domain/room_furniture_catalog.dart';
import 'package:toggle_me/features/room/presentation/room_scene_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const store = RoomLayoutStore(11, 65, 42);
  final layout = jsonDecode(
    File('docs/room-furniture-backend-layout.json').readAsStringSync(),
  );
  final items = [
    for (final row in layout['roomFurniture'])
      RoomFurniture.fromJson({
        ...row as Map,
        'furnitureTypeId': row['renderOrder'],
        'variantId': 100 + (row['renderOrder'] as int),
      }),
  ];
  final pose = RoomPose.parse({
    ...items.first.scene,
    'position': {'x': 0.1, 'y': 0.37, 'z': 0.7},
    'rotationQuaternion': {'x': 0.5, 'y': -0.5, 'z': 0.5, 'w': 0.5},
    'hidden': true,
    'variantId': 999,
  })!;

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('server furniture ignores old local data but fallback box restores', () async {
    final first = items.first;
    final prefs = await SharedPreferences.getInstance();
    const key = 'room.layout.v1.11.65.42';
    final legacyKey =
        '${first.typeId}:${first.scene['variantId']}:${first.scene['objectNodeName']}';
    await prefs.setString(key, jsonEncode({legacyKey: pose.values}));
    final withBox = RoomFurniture.withYardBox(items);
    final box = withBox.last;
    final boxPose = RoomPose.parse({
      ...box.scene,
      'rotationQuaternion': {'x': 0, 'y': 1, 'z': 0, 'w': 0},
    })!;
    await store.save([box.copyWith(pose: boxPose, hidden: true)]);
    final restored = await store.restore(withBox);
    expect(restored.first.scene, first.scene);
    expect(restored.first.localPose, isNull);
    expect(restored.last.hidden, isTrue);
    expect(
      restored.last.scene['rotationQuaternion'],
      boxPose.values['rotationQuaternion'],
    );
    expect(jsonDecode(prefs.getString(key)!)[legacyKey], pose.values);
    expect(
      (await const RoomLayoutStore(12, 65, 42).restore(withBox)).last.hidden,
      isFalse,
    );
  });

  test('unusable poses cannot replace server transforms', () {
    for (final invalid in [
      {
        'scale': {'x': 0, 'y': 1, 'z': 1},
      },
      {
        'position': {'x': double.nan, 'y': 0, 'z': 0},
      },
      {
        'rotationQuaternion': {'x': 0, 'y': 0, 'z': 0, 'w': 0},
      },
      {
        'rotationQuaternion': {'x': 0},
      },
    ]) {
      expect(RoomPose.parse({...pose.values, ...invalid}), isNull);
    }
  });

  test('migration layout shows five server furniture types and local box', () {
    final serverItems = [
      for (final item in items)
        if (item.code == 'desk')
          RoomFurniture.fromJson({
            ...item.scene,
            'furnitureTypeCode': 'bookshelf',
          })
        else
          item,
    ];
    final editable = RoomFurniture.withYardBox(serverItems)
        .where(
          (item) =>
              !item.hidden && RoomFurnitureCatalog.forFurniture(item) != null,
        )
        .toList();
    expect(
      editable.map((item) => item.code),
      unorderedEquals(['mirror', 'fridge', 'desk', 'vanity', 'tv', 'box']),
    );
    expect(editable.where((item) => item.isLocalBox), hasLength(1));
  });

  test('main and guest scenes never install the placement editor', () {
    for (final bridge in [roomSceneBridge, roomSceneBridgeFor(items)]) {
      expect(bridge, isNot(contains('globalThis.roomEdit =')));
    }
    expect(
      roomSceneBridgeFor(items, editing: true),
      contains('globalThis.roomEdit ='),
    );
  });
}
