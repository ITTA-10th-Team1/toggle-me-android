import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:toggle_me/app/router/app_routes.dart';
import 'package:toggle_me/features/auth/data/models/login_method.dart';
import 'package:toggle_me/features/settings/data/models/settings_account.dart';
import 'package:toggle_me/features/settings/data/settings_service.dart';
import 'package:toggle_me/features/settings/presentation/password_change_screen.dart';

import 'fake_settings_service.dart';

void main() {
  Future<FakeSettingsService> openScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final service = FakeSettingsService(
      const SettingsAccount.member(
        nickname: '토글이',
        loginMethod: LoginMethod.local,
      ),
    );
    final router = GoRouter(
      initialLocation: AppRoutes.settings,
      routes: [
        GoRoute(
          path: AppRoutes.settings,
          builder: (_, _) => const Scaffold(body: Text('SETTINGS')),
        ),
        GoRoute(
          path: AppRoutes.settingsPassword,
          builder: (_, _) => PasswordChangeScreen(service: service),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    router.push(AppRoutes.settingsPassword);
    await tester.pumpAndSettle();
    return service;
  }

  Finder field(int index) => find.byType(TextField).at(index);

  FilledButton button(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byType(FilledButton));

  testWidgets('세 칸을 규칙대로 채워야 변경하기가 켜진다', (tester) async {
    await openScreen(tester);
    expect(button(tester).onPressed, isNull);

    await tester.enterText(field(0), 'old1234!');
    await tester.enterText(field(1), 'new1234!');
    await tester.pump();
    expect(button(tester).onPressed, isNull);

    await tester.enterText(field(2), 'new1234!');
    await tester.pump();
    expect(button(tester).onPressed, isNotNull);
  });

  testWidgets('새 비밀번호가 규칙에 안 맞거나 확인이 다르면 안내한다', (tester) async {
    await openScreen(tester);

    await tester.enterText(field(1), 'short');
    await tester.enterText(field(2), 'other');
    await tester.pump();

    // 새 비밀번호 칸을 벗어나야 규칙 안내가 나와요.
    expect(find.text('영문, 숫자, 특수문자 포함 8~16자로 입력해 주세요.'), findsOneWidget);
    expect(find.text('새 비밀번호가 일치하지 않아요.'), findsOneWidget);
    expect(button(tester).onPressed, isNull);
  });

  testWidgets('성공하면 요청을 보내고 설정으로 돌아간다', (tester) async {
    final service = await openScreen(tester);

    await tester.enterText(field(0), 'old1234!');
    await tester.enterText(field(1), 'new1234!');
    await tester.enterText(field(2), 'new1234!');
    await tester.pump();
    await tester.tap(find.text('변경하기'));
    await tester.pumpAndSettle();

    expect(service.passwordChanges.single, (
      current: 'old1234!',
      next: 'new1234!',
    ));
    expect(find.text('SETTINGS'), findsOneWidget);
    expect(find.text('비밀번호를 바꿨어요.'), findsOneWidget);
  });

  testWidgets('현재 비밀번호가 틀리면 그 칸 아래에 알려주고 화면에 남는다', (tester) async {
    final service = await openScreen(tester);
    service.passwordError = const PasswordChangeException(
      '현재 비밀번호가 올바르지 않습니다.',
      isCurrentPasswordWrong: true,
    );

    await tester.enterText(field(0), 'wrong12!');
    await tester.enterText(field(1), 'new1234!');
    await tester.enterText(field(2), 'new1234!');
    await tester.pump();
    await tester.tap(find.text('변경하기'));
    await tester.pumpAndSettle();

    expect(find.text('현재 비밀번호가 올바르지 않습니다.'), findsOneWidget);
    expect(find.text('비밀번호 변경'), findsOneWidget);
  });

  group('요청 중 뒤로가기', () {
    Future<FakeSettingsService> submitAndWait(WidgetTester tester) async {
      final service = await openScreen(tester);
      service.gate = Completer<void>();
      await tester.enterText(field(0), 'old1234!');
      await tester.enterText(field(1), 'new1234!');
      await tester.enterText(field(2), 'new1234!');
      await tester.pump();
      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      return service;
    }

    Future<void> tryBothBacks(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pump();
    }

    testWidgets('요청 중에는 ←와 휴대폰 뒤로가기를 막고, 성공하면 설정으로 간다', (tester) async {
      final service = await submitAndWait(tester);

      await tryBothBacks(tester);
      expect(find.text('SETTINGS'), findsNothing);
      expect(find.text('요청을 처리하고 있어요. 잠시만 기다려 주세요.'), findsWidgets);

      service.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('SETTINGS'), findsOneWidget);
    });

    testWidgets('요청이 실패하면 다시 뒤로 갈 수 있다', (tester) async {
      final service = await submitAndWait(tester);
      service.passwordError = const SettingsException();

      await tryBothBacks(tester);
      expect(find.text('SETTINGS'), findsNothing);

      service.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('SETTINGS'), findsNothing);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('SETTINGS'), findsOneWidget);
    });
  });
}
