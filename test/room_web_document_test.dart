import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:toggle_me/features/room/domain/room_data.dart';
import 'package:toggle_me/features/room/presentation/room_web_document.dart';
import 'package:toggle_me/features/room/presentation/room_scene_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'room includes a single pickable box with the supplied tape geometry',
    () {
      Map load(String path) {
        final bytes = File('assets/models/$path.glb').readAsBytesSync();
        final size = ByteData.sublistView(bytes).getUint32(12, Endian.little);
        return jsonDecode(utf8.decode(bytes.sublist(20, 20 + size))) as Map;
      }

      final room = load('toggleme_room');
      final box = load('Open_Box_Tape');
      final node = (room['nodes'] as List).singleWhere(
        (n) => n['name'] == 'Box',
      );
      expect(room['nodes'][node['children'].single]['name'], 'Packing Tape');
      expect(
        (room['accessors'] as List)
            .skip(room['accessors'].length - 6)
            .map((a) => a['count']),
        (box['accessors'] as List).map((a) => a['count']),
      );
      expect(roomSceneBridge, contains('"Box":"box"'));
      expect(RoomFurniture.withYardBox([]).single.isLocalBox, isTrue);
      final realBox = RoomFurniture.fromJson({
        ...RoomFurniture.yardBox,
        'furnitureTypeId': 73,
        'variantId': 92,
      });
      expect(RoomFurniture.withYardBox([realBox]).single.typeId, 73);
    },
  );

  test(
    'web room resolves model and matching bundled viewer below app base',
    () {
      final html = roomWebDocument(
        Uri.parse('https://example.com/app/#/room'),
        roomSceneBridge,
      );
      expect(
        html,
        contains(
          'https://example.com/app/assets/assets/models/toggleme_room.glb',
        ),
      );
      expect(
        html,
        contains(
          'https://example.com/app/assets/packages/model_viewer_plus/assets/model-viewer.min.js',
        ),
      );
      expect(html, contains('type="module"'));
      expect(html, contains('slot="progress-bar"'));
      expect(html, contains("globalThis.RoomStatus ="));
      expect(html, contains("globalThis.RoomFurniture ="));
      expect(html, contains(roomSceneBridge));
      expect(html, contains('"https://example.com"'));
    },
  );

  test(
    'save sparkle uses only the visible furniture matching the saved ID',
    () {
      final furniture = [
        RoomFurniture.fromJson({
          'furnitureTypeId': 71,
          'furnitureTypeCode': 'mirror',
          'objectNodeName': 'stand',
          'hidden': true,
        }),
        RoomFurniture.fromJson({
          'furnitureTypeId': 82,
          'furnitureTypeCode': 'fridge',
          'objectNodeName': 'body',
          'hidden': false,
        }),
      ];
      final bridge = roomSceneBridgeFor(
        furniture,
        sparklingFurnitureTypeId: 82,
      );
      expect(bridge, contains('return playRoomSaveSparkle(viewer, "body");'));
      expect(bridge, contains('const size = index % 2 === 0 ? 12 : 15;'));
      expect(bridge, contains('onRoomReady = null;'));
      for (final id in [null, 71, 99]) {
        expect(
          roomSceneBridgeFor(furniture, sparklingFurnitureTypeId: id),
          isNot(contains('function playRoomSaveSparkle')),
        );
      }
    },
  );
}
