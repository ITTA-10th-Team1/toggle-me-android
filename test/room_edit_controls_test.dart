import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toggle_me/features/guide/data/guide_progress_store.dart';
import 'package:toggle_me/features/guide/presentation/tutorial_coach.dart';
import 'package:toggle_me/features/room/presentation/room_edit_controls.dart';

void main() {
  testWidgets(
    'selection controls route rotation and drag, and lock box movement',
    (tester) async {
      final outline = GlobalKey();
      final rotate = GlobalKey();
      final commands = <(String, Offset?)>[];
      Future<void> show({required bool fixed}) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 350,
              child: RoomEditControls(
                bounds: const Rect.fromLTRB(.5, .4, .7, .7),
                outlineKey: outline,
                rotateKey: rotate,
                label: fixed ? '상자' : '냉장고',
                fixed: fixed,
                onCommand: (command, delta) => commands.add((command, delta)),
              ),
            ),
          ),
        ),
      );
      await show(fixed: false);
      final rect = tester.getRect(find.byKey(outline));
      expect(rect.left, closeTo(147, .01));
      expect(rect.top, closeTo(137, .01));
      expect(rect.right, closeTo(213, .01));
      expect(rect.bottom, closeTo(248, .01));
      await tester.tap(find.byKey(rotate));
      final move = find.bySemanticsLabel('가구 이동');
      final moveIcon = tester.getRect(find.byIcon(Icons.open_with_rounded));
      final drag = await tester.startGesture(tester.getCenter(move));
      await drag.moveBy(const Offset(25, 8));
      await drag.up();
      expect(commands.map((command) => command.$1), [
        'rotate',
        'handleStart',
        'handleMove',
        'handleEnd',
      ]);
      expect(commands[2].$2, const Offset(25, 8));
      commands.clear();
      await show(fixed: true);
      expect(find.byKey(rotate), findsOneWidget);
      expect(move, findsNothing);
      final lock = find.byIcon(Icons.lock_outline);
      expect(lock, findsOneWidget);
      expect(tester.getRect(lock), moveIcon);
      final lockedDrag = await tester.startGesture(tester.getCenter(lock));
      await lockedDrag.moveBy(const Offset(25, 8));
      await lockedDrag.up();
      expect(commands, isEmpty);
      await tester.tap(find.byKey(rotate));
      expect(commands.map((command) => command.$1), ['rotate']);
      expect(find.text('상자 · 위치 고정'), findsOneWidget);
    },
  );

  testWidgets('room edit coach advances separately and can be exited', (
    tester,
  ) async {
    final target = GlobalKey();
    int step = 1;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => TutorialCoach(
              onExit: () => setState(() => step = 0),
              step: step == 0
                  ? null
                  : CoachStep(
                      step,
                      target,
                      '가구 편집 안내',
                      roomEdit: true,
                      action: step < 5 ? '다음' : null,
                      onNext: step < 5 ? () => setState(() => step++) : null,
                    ),
              child: Align(
                alignment: Alignment.center,
                child: SizedBox(key: target, width: 70, height: 60),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1/5'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('다음'));
      await tester.pumpAndSettle();
    }
    expect(find.text('5/5'), findsOneWidget);
    expect(find.text('다음'), findsNothing);
    await tester.tap(find.text('나가기 ›'));
    await tester.pumpAndSettle();
    expect(find.text('가구 편집 안내'), findsNothing);
  });

  test(
    'edit guide completion is per account and separate from usage guide',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final store = GuideProgressStore();
      await store.complete(1);
      expect(await store.hasCompletedRoomEdit(1), false);
      await store.completeRoomEdit(1);
      expect(await GuideProgressStore().hasCompletedRoomEdit(1), true);
      expect(await store.hasCompletedRoomEdit(2), false);
    },
  );
}
