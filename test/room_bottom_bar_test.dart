import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:toggle_me/app/theme/app_theme.dart';
import 'package:toggle_me/features/room/presentation/room_background.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toggle_me/features/room/presentation/room_bottom_bar.dart';

void main() {
  testWidgets('the floor clears the inner fence posts on home and in edit', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.padding = const FakeViewPadding(bottom: 48);
    addTearDown(tester.view.resetPadding);
    const key = ValueKey('room camera');
    for (final size in const [
      Size(360, 800),
      Size(412, 892),
      Size(360, 640),
      Size(412, 408),
    ]) {
      final editing = size.height == 408;
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        MaterialApp(
          home: RoomBackground(
            editing: editing,
            child: Stack(
              fit: StackFit.expand,
              children: [
                RoomStage(
                  editing: editing,
                  child: const SizedBox.expand(key: key),
                ),
                if (!editing)
                  const SafeArea(
                    child: Column(
                      children: [
                        Spacer(),
                        RoomRecordHint(),
                        SizedBox(height: 12),
                        RoomBottomBar(),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final scene = tester.getRect(find.byKey(key));
      expect(scene.center, size.center(Offset.zero));
      final artwork = tester.getRect(
        find.descendant(
          of: find.byType(FractionallySizedBox),
          matching: find.byType(SvgPicture),
        ),
      );
      if (!editing) {
        final hint = tester.getRect(find.byType(RoomRecordHint));
        expect(scene.center.dy + scene.width * .576, lessThan(hint.top));
      }
      final fenceTop = artwork.top + artwork.height * 522 / 800;
      expect(fenceTop - (scene.center.dy + scene.width * .28), greaterThan(12));
      expect(scene.height / scene.width, greaterThanOrEqualTo(1.19));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('yard covers the viewport, independent of system insets', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await (FontLoader(
      'Pretendard',
    )..addFont(rootBundle.load('assets/fonts/PretendardVariable.ttf'))).load();
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: RepaintBoundary(
          key: key,
          child: Scaffold(
            body: RoomBackground(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 40),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const RoomRecordHint(),
                      const SizedBox(height: 12),
                      RoomBottomBar(onRecord: () {}, onShare: () {}),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(RoomBackground)), const Size(360, 800));
    expect(tester.getRect(find.byType(ElevatedButton)).top, closeTo(686.5, .1));
    final capsule = find.descendant(
      of: find.byType(RoomBottomBar),
      matching: find.byWidgetPredicate(
        (w) => w is Container && w.decoration is ShapeDecoration,
      ),
    );
    final decoration =
        tester.widget<Container>(capsule).decoration as ShapeDecoration;
    expect((decoration.shape as StadiumBorder).side, BorderSide.none);
    expect(tester.getRect(capsule).bottom, 800 - 40 - 16);
    if (const bool.fromEnvironment('GUIDE_PREVIEW')) {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(key),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/yard-preview.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
    expect(tester.takeException(), isNull);
  });
  testWidgets('the home bar shows only recording and sharing', (tester) async {
    final actions = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: 350,
              child: RoomBottomBar(
                onRecord: () => actions.add('record'),
                onShare: () => actions.add('share'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('기록하기'));
    await tester.tap(find.byTooltip('공유하기'));
    for (final label in ['방명록', '상점', '무드레포트']) {
      expect(find.byTooltip(label), findsNothing);
    }
    expect(actions, ['record', 'share']);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'capsule fits a narrow phone and keeps fixed gaps between action regions',
    (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: RoomBottomBar(onRecord: () {}, onShare: () {}),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final record = tester.getRect(find.byType(ElevatedButton));
      final share = tester.getRect(find.byTooltip('공유하기'));
      expect(share.left - record.right, closeTo(7.4, 0.01));
      expect(share.width, 52);
      expect(record.width, 160);
      expect((share.right + record.left) / 2, closeTo(160, .01));
      expect(record.height, 52);
      expect(tester.takeException(), isNull);
    },
  );
}
