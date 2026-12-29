import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toggle_me/features/room/presentation/room_action_icon.dart';

void main() {
  testWidgets('room edit uses the design SVG in the existing 46px button', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Center(child: RoomActionIcon(edit: true))),
    );
    await tester.pumpAndSettle();

    final icon = find.byType(SvgPicture);
    expect(icon, findsOneWidget);
    expect(tester.getSize(find.byType(RoomActionIcon)), const Size(46, 46));
    expect(tester.getSize(icon), const Size(24, 24));
    final asset = await rootBundle.loadString(
      'assets/room/icons/room_edit.svg',
    );
    expect(asset, contains('fill="#8C8C8C"'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('share keeps its existing painted icon', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Center(child: RoomActionIcon())),
    );
    expect(find.byType(SvgPicture), findsNothing);
    expect(tester.getSize(find.byType(RoomActionIcon)), const Size(46, 46));
  });
}
