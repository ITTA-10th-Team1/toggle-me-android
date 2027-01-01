import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:toggle_me/core/network/member_api.dart';
import 'package:toggle_me/features/auth/data/token_storage.dart';
import 'package:toggle_me/features/item/presentation/item_upload_screen.dart';
import 'package:toggle_me/features/item/presentation/providers/item_upload_provider.dart';
import 'package:toggle_me/features/room/data/room_repository.dart';
import 'package:toggle_me/features/room/domain/room_data.dart';
import 'package:toggle_me/features/item/model/item_model.dart';
import 'package:toggle_me/features/item/model/item_extra_link.dart';

class _Tokens extends TokenStorage {
  @override
  Future<String?> getAccessToken() async => 'test-access';
  @override
  Future<String?> getRefreshToken() async => 'test-refresh';
}

class _RoomRepo extends RoomRepository {
  _RoomRepo({this.empty = false}) : super(MemberApi(tokens: _Tokens()));
  final bool empty;
  @override
  Future<List<Map<String, dynamic>>> list(
    String path, {
    MemberApiSession? session,
  }) async {
    if (path == '/api/v1/furniture-types') {
      return [
        {'id': 126, 'code': 'box'},
      ];
    }

    expect(path, '/api/v1/rooms');

    return empty
        ? []
        : [
            {'id': 83},
          ];
  }

  @override
  Future<List<RoomFurniture>> furnitureForRoom(
    int id, {
    int floorNumber = 1,
    MemberApiSession? session,
  }) async {
    expect(id, 83);
    return [
      RoomFurniture.fromJson({
        'furnitureTypeId': 71,
        'furnitureTypeCode': 'mirror',
        'hidden': false,
      }),
      RoomFurniture.fromJson({
        'furnitureTypeId': 82,
        'furnitureTypeCode': 'fridge',
        'hidden': true,
      }),
      RoomFurniture.fromJson({
        'furnitureTypeId': 103,
        'furnitureTypeCode': 'bookshelf',
        'objectNodeName': 'desk',
        'hidden': false,
      }),
    ];
  }
}

class _Upload extends ItemUploadNotifier {
  _Upload({this.succeeds = false});

  final bool succeeds;
  int? submittedId;
  String? submittedVisibility;
  void ready() {
    final bytes = File('assets/room/raster/profile.png').readAsBytesSync();
    state = ItemUploadState(
      selectedImage: XFile.fromData(bytes, name: 'test.png'),
      selectedImageBytes: bytes,
      imageKey: 'test/image.png',
    );
  }

  @override
  Future<bool> submit({
    List<ItemExtraLink> extraLinks = const [],
    required int furnitureTypeId,
    int floorNumber = 1,
    required String memo,
    required String visibility,
    String? linkUrl,
  }) async {
    submittedId = furnitureTypeId;
    submittedVisibility = visibility;
    return succeeds;
  }
}

Future<void> selectDesk(WidgetTester tester, String name) async {
  await tester.scrollUntilVisible(
    find.text(name),
    150,
    scrollable: find.descendant(
      of: find.byType(ListView),
      matching: find.byType(Scrollable),
    ),
  );
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
}

void main() {
  test(
    'server bookshelf desk normalizes placement while preserving actual ID',
    () {
      final item = RoomFurniture.fromJson({
        'furnitureTypeId': 3,
        'furnitureTypeCode': 'bookshelf',
        'objectNodeName': 'desk',
        'hidden': false,
        'variantId': 4,
      });
      expect(item.code, 'desk');
      expect(item.scene['furnitureTypeCode'], 'desk');
      expect(item.typeId, 3);
      expect(item.scene['variantId'], 4);
      expect(item.hidden, false);
      final shelf = RoomFurniture.fromJson({
        'furnitureTypeId': 9,
        'furnitureTypeCode': 'bookshelf',
        'objectNodeName': 'shelf',
        'hidden': true,
      });
      expect(shelf.code, 'bookshelf');
      expect(shelf.hidden, true);
    },
  );
  test(
    'recording catalog uses actual placed IDs and excludes hidden furniture',
    () async {
      final c = ProviderContainer.test(
        overrides: [
          recordingRoomRepositoryProvider.overrideWithValue(_RoomRepo()),
        ],
      );
      expect(await c.read(recordingFurnitureProvider(1).future), {
        'mirror': 71,
        'desk': 103,
        'box': 126,
      });
    },
  );
  test('no room does not allow furniture recording', () async {
    final c = ProviderContainer.test(
      overrides: [
        recordingRoomRepositoryProvider.overrideWithValue(
          _RoomRepo(empty: true),
        ),
      ],
    );

    expect(await c.read(recordingFurnitureProvider(1).future), isEmpty);
  });
  for (final choice in {'거울': 71, '냉장고': 82, '책상': 103, '상자': 126}.entries) {
    testWidgets(
      'record submission uses server furniture ID for ${choice.key}',
      (tester) async {
        final upload = _Upload();
        final c = ProviderContainer.test(
          overrides: [
            recordingFurnitureProvider.overrideWith(
              (ref, floorNumber) async => {
                'mirror': 71,
                'fridge': 82,
                'desk': 103,
                'box': 126,
              },
            ),
            itemUploadProvider.overrideWith(() => upload),
          ],
        );
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: c,
            child: const MaterialApp(home: ItemUploadScreen()),
          ),
        );
        await tester.pumpAndSettle();
        await selectDesk(tester, choice.key);
        c.read(itemUploadProvider.notifier);
        upload.ready();
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('기록하기'));
        await tester.tap(find.text('기록하기'));
        await tester.pumpAndSettle();
        expect(upload.submittedId, choice.value);
        expect(upload.submittedVisibility, 'PUBLIC');
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'successful recording returns the saved furniture ID to the room',
    (tester) async {
      final upload = _Upload(succeeds: true);
      final container = ProviderContainer.test(
        overrides: [
          recordingFurnitureProvider.overrideWith(
            (ref, floorNumber) async => {'mirror': 71, 'desk': 103},
          ),
          itemUploadProvider.overrideWith(() => upload),
        ],
      );
      int? savedFurnitureId;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  savedFurnitureId = await context.push<int>('/record');
                },
                child: const Text('Open recording'),
              ),
            ),
          ),
          GoRoute(
            path: '/record',
            builder: (context, state) => const ItemUploadScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.tap(find.text('Open recording'));
      await tester.pumpAndSettle();
      await selectDesk(tester, '책상');
      upload.ready();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('기록하기'));
      await tester.tap(find.text('기록하기'));
      await tester.pumpAndSettle();
      expect(savedFurnitureId, 103);
      expect(find.text('Open recording'), findsOneWidget);
    },
  );
  testWidgets(
    'unregistered desk stays visible as a category but cannot submit a fake ID',
    (tester) async {
      final upload = _Upload();
      final c = ProviderContainer.test(
        overrides: [
          recordingFurnitureProvider.overrideWith(
            (ref, floorNumber) async => {'mirror': 71, 'fridge': 82},
          ),
          itemUploadProvider.overrideWith(() => upload),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: const MaterialApp(home: ItemUploadScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await selectDesk(tester, '책상');
      expect(find.text('책상은 아직 방에 배치되지 않았어요.'), findsOneWidget);
      expect(upload.submittedId, isNull);
    },
  );
  test('all five room placements match the bundled root transforms', () {
    final bytes = File('assets/models/toggleme_room.glb').readAsBytesSync();
    final size = bytes.buffer.asByteData().getUint32(12, Endian.little);
    final glb = jsonDecode(utf8.decode(bytes.sublist(20, 20 + size))) as Map;
    final nodes = glb['nodes'] as List;
    final roots = (glb['scenes'][glb['scene']]['nodes'] as List).map(
      (i) => nodes[i] as Map,
    );
    final layout = jsonDecode(
      File('docs/room-furniture-backend-layout.json').readAsStringSync(),
    ) as Map;
    final furniture = (layout['roomFurniture'] as List).cast<Map>();
    expect(furniture.map((e) => e['furnitureTypeCode']), [
      'mirror',
      'fridge',
      'desk',
      'vanity',
      'tv',
    ]);
    for (final item in furniture) {
      final node = roots.singleWhere(
        (n) => n['name'] == item['objectNodeName'],
      );
      expect(node['translation'], (item['position'] as Map).values.toList());
      expect(
        node['rotation'] ?? [0, 0, 0, 1],
        (item['rotationQuaternion'] as Map).values.toList(),
      );
      expect(
        node['scale'] ?? [1, 1, 1],
        (item['scale'] as Map).values.toList(),
      );
    }
    final desk = roots.singleWhere((n) => n['name'] == 'desk');
    expect((desk['children'] as List).map((i) => nodes[i]['name']).toSet(), {
      'Chair assembly',
      'Desk assembly',
      'Desk assembly.001',
    });
    expect(
      roots.singleWhere((n) => n['name'] == 'vanity')['children'],
      hasLength(18),
    );
    expect(
      roots.singleWhere((n) => n['name'] == 'tv')['children'],
      hasLength(21),
    );
    expect(roots.map((n) => n['name']).toSet(), {
      'wall',
      'floor',
      'Box',
      'Plane.004',
      'Plane.005',
      'stand',
      'body',
      'desk',
      'vanity',
      'tv',
    });
  });
}
