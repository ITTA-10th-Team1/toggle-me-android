import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:toggle_me/app/router/app_routes.dart';
import 'package:toggle_me/features/auth/data/models/login_method.dart';
import 'package:toggle_me/features/settings/data/models/settings_account.dart';
import 'package:toggle_me/features/settings/data/settings_service.dart';
import 'package:toggle_me/features/settings/presentation/settings_screen.dart';

import 'fake_settings_service.dart';

void main() {
  /// 홈(ROOM) → 설정으로 들어온 상태의 작은 앱
  Future<void> openSettings(
    WidgetTester tester,
    SettingsService service,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Widget page(String text) => Scaffold(body: Text(text));
    final router = GoRouter(
      initialLocation: AppRoutes.room,
      routes: [
        GoRoute(path: AppRoutes.room, builder: (_, _) => page('ROOM')),
        GoRoute(
          path: AppRoutes.settings,
          builder: (_, _) => SettingsScreen(service: service),
        ),
        GoRoute(
          path: AppRoutes.mypage,
          builder: (_, state) => page('MYPAGE ${state.uri.query}'),
        ),
        GoRoute(
          path: AppRoutes.settingsPassword,
          builder: (_, _) => page('PASSWORD'),
        ),
        GoRoute(
          path: AppRoutes.settingsTerms,
          builder: (_, _) => page('TERMS'),
        ),
        GoRoute(
          path: AppRoutes.settingsPrivacy,
          builder: (_, _) => page('PRIVACY'),
        ),
        GoRoute(path: AppRoutes.login, builder: (_, _) => page('LOGIN')),
        GoRoute(
          path: AppRoutes.onboarding,
          builder: (_, _) => page('ONBOARDING'),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    router.push(AppRoutes.settings);
    await tester.pumpAndSettle();
  }

  const local = SettingsAccount.member(
    nickname: '토글이',
    loginMethod: LoginMethod.local,
  );
  const kakao = SettingsAccount.member(
    nickname: '토글이',
    loginMethod: LoginMethod.kakao,
  );

  group('로그인 방식별 화면', () {
    testWidgets('자체 로그인: 비밀번호 변경과 로그아웃이 보인다', (tester) async {
      await openSettings(tester, FakeSettingsService(local));

      expect(find.text('토글이'), findsOneWidget);
      expect(find.text('계정 정보'), findsOneWidget);
      expect(find.text('자체 로그인'), findsOneWidget);
      expect(find.text('비밀번호 변경'), findsOneWidget);
      expect(find.text('로그아웃'), findsOneWidget);
      expect(find.text('회원 탈퇴'), findsOneWidget);
      expect(find.text('1.0.0'), findsOneWidget);
    });

    testWidgets('카카오: 비밀번호 변경이 없고 "카카오 로그인"만 보인다', (tester) async {
      await openSettings(tester, FakeSettingsService(kakao));

      expect(find.text('카카오 로그인'), findsOneWidget);
      expect(find.text('비밀번호 변경'), findsNothing);
      expect(find.text('로그아웃'), findsOneWidget);
    });

    testWidgets('구글: "구글 로그인"이 보인다', (tester) async {
      await openSettings(
        tester,
        FakeSettingsService(
          const SettingsAccount.member(
            nickname: '토글이',
            loginMethod: LoginMethod.google,
          ),
        ),
      );

      expect(find.text('구글 로그인'), findsOneWidget);
      expect(find.text('비밀번호 변경'), findsNothing);
    });

    testWidgets('비회원: "비회원", 회원가입하기가 보이고 로그아웃은 없다', (tester) async {
      await openSettings(
        tester,
        FakeSettingsService(const SettingsAccount.guest()),
      );

      expect(find.text('비회원'), findsOneWidget);
      expect(find.text('회원가입하기'), findsOneWidget);
      expect(find.text('계정 정보'), findsNothing);
      expect(find.text('로그아웃'), findsNothing);
      expect(find.text('회원 탈퇴'), findsOneWidget);
    });

    testWidgets('로그인하지 않았으면 로그인 안내를 보여준다', (tester) async {
      await openSettings(
        tester,
        FakeSettingsService(local)
          ..loadError = const SettingsLoginRequiredException(),
      );

      expect(find.text('로그인하면 설정을 볼 수 있어요.'), findsOneWidget);
    });
  });

  group('이동', () {
    testWidgets('프로필 카드를 누르면 설정에서 연 마이페이지로 간다', (tester) async {
      await openSettings(tester, FakeSettingsService(local));

      await tester.tap(find.text('토글이'));
      await tester.pumpAndSettle();
      expect(find.text('MYPAGE from=settings'), findsOneWidget);
    });

    testWidgets('마이페이지에서 닉네임을 바꾸고 돌아오면 새 닉네임이 보인다', (tester) async {
      final service = FakeSettingsService(local);
      await openSettings(tester, service);

      await tester.tap(find.text('토글이'));
      await tester.pumpAndSettle();
      service.account = const SettingsAccount.member(
        nickname: '새이름',
        loginMethod: LoginMethod.local,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('새이름'), findsOneWidget);
      expect(find.text('토글이'), findsNothing);
    });

    testWidgets('마이페이지에서 돌아와 새로 고치지 못해도 설정은 그대로 보인다', (tester) async {
      final service = FakeSettingsService(local);
      await openSettings(tester, service);

      await tester.tap(find.text('토글이'));
      await tester.pumpAndSettle();
      service.loadError = const SettingsException();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('토글이'), findsOneWidget);
      expect(find.text('로그아웃'), findsOneWidget);
    });

    testWidgets('비밀번호 변경, 약관, 처리방침으로 간다', (tester) async {
      await openSettings(tester, FakeSettingsService(local));

      for (final (label, page) in [
        ('비밀번호 변경', 'PASSWORD'),
        ('이용약관', 'TERMS'),
        ('개인정보 처리방침', 'PRIVACY'),
      ]) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(find.text(page), findsOneWidget);
        GoRouter.of(tester.element(find.text(page))).pop();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('뒤로가기를 누르면 홈으로 돌아간다', (tester) async {
      await openSettings(tester, FakeSettingsService(local));

      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();
      expect(find.text('ROOM'), findsOneWidget);
    });
  });

  group('AI 사진 분석 동의', () {
    Switch aiSwitch(WidgetTester tester) => tester.widget<Switch>(
      find.descendant(
        of: find.ancestor(
          of: find.text('AI 사진 분석'),
          matching: find.byType(InkWell),
        ),
        matching: find.byType(Switch),
      ),
    );

    testWidgets('서버가 동의 상태를 주면 스위치로 보여주고, 끄면 철회한다', (tester) async {
      final service = FakeSettingsService(
        const SettingsAccount.member(nickname: '토글이', aiPhotoConsented: true),
      );
      await openSettings(tester, service);

      expect(aiSwitch(tester).value, isTrue);

      await tester.tap(find.text('AI 사진 분석'));
      await tester.pumpAndSettle();

      expect(service.aiPhotoChanges, [false]);
      expect(aiSwitch(tester).value, isFalse);
    });

    testWidgets('꺼져 있으면 켜서 동의한다', (tester) async {
      final service = FakeSettingsService(
        const SettingsAccount.member(nickname: '토글이', aiPhotoConsented: false),
      );
      await openSettings(tester, service);

      await tester.tap(find.text('AI 사진 분석'));
      await tester.pumpAndSettle();

      expect(service.aiPhotoChanges, [true]);
      expect(aiSwitch(tester).value, isTrue);
    });

    testWidgets('저장하지 못하면 안내하고 원래대로 둔다', (tester) async {
      final service = FakeSettingsService(
        const SettingsAccount.member(nickname: '토글이', aiPhotoConsented: true),
      )..aiPhotoError = const SettingsException('잠시 후 다시 시도해 주세요.');
      await openSettings(tester, service);

      await tester.tap(find.text('AI 사진 분석'));
      await tester.pumpAndSettle();

      expect(find.text('잠시 후 다시 시도해 주세요.'), findsOneWidget);
      expect(aiSwitch(tester).value, isTrue);
    });

    testWidgets('서버에 동의 기능이 없거나 비회원이면 스위치를 숨긴다', (tester) async {
      await openSettings(tester, FakeSettingsService(local));
      expect(find.text('AI 사진 분석'), findsNothing);
    });
  });

  group('로그아웃', () {
    testWidgets('확인을 누르면 로그아웃하고 로그인 화면으로 간다', (tester) async {
      final service = FakeSettingsService(local);
      await openSettings(tester, service);

      await tester.tap(find.text('로그아웃'));
      await tester.pumpAndSettle();
      expect(find.text('로그아웃할까요?'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, '로그아웃'));
      await tester.pumpAndSettle();
      expect(service.logoutCount, 1);
      expect(find.text('LOGIN'), findsOneWidget);
    });

    testWidgets('요청 중에는 ←와 휴대폰 뒤로가기를 막고, 끝나면 로그인 화면으로 간다', (tester) async {
      final service = FakeSettingsService(local)..gate = Completer<void>();
      await openSettings(tester, service);

      await tester.tap(find.text('로그아웃'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '로그아웃'));
      await tester.pump();

      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.tap(find.byTooltip('뒤로가기'), warnIfMissed: false);
      await tester.pump();
      expect(find.text('ROOM'), findsNothing);
      expect(find.text('요청을 처리하고 있어요. 잠시만 기다려 주세요.'), findsWidgets);

      service.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('LOGIN'), findsOneWidget);
    });

    testWidgets('기기 저장소 오류가 나면 로딩을 끝내고 다시 시도할 수 있다', (tester) async {
      final service = FakeSettingsService(local)
        ..logoutError = Exception('storage');
      await openSettings(tester, service);

      await tester.tap(find.text('로그아웃'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '로그아웃'));
      await tester.pumpAndSettle();

      expect(find.text('LOGIN'), findsNothing);
      expect(find.text('로그아웃하지 못했어요. 다시 시도해 주세요.'), findsOneWidget);

      // 다시 시도하면 이번에는 로그아웃돼요.
      service.logoutError = null;
      await tester.tap(find.text('로그아웃').first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '로그아웃'));
      await tester.pumpAndSettle();
      expect(service.logoutCount, 2);
      expect(find.text('LOGIN'), findsOneWidget);
    });

    testWidgets('취소하면 로그아웃하지 않는다', (tester) async {
      final service = FakeSettingsService(local);
      await openSettings(tester, service);

      await tester.tap(find.text('로그아웃'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();

      expect(service.logoutCount, 0);
      expect(find.text('설정'), findsOneWidget);
    });
  });

  group('회원 탈퇴', () {
    Future<void> confirmWithdraw(WidgetTester tester) async {
      await tester.tap(find.text('회원 탈퇴'));
      await tester.pumpAndSettle();
      expect(find.text('정말 탈퇴할까요?'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, '탈퇴하기'));
      await tester.pumpAndSettle();
    }

    testWidgets('자체 계정은 비밀번호를 받아 탈퇴하고 온보딩으로 간다', (tester) async {
      final service = FakeSettingsService(local);
      await openSettings(tester, service);

      await confirmWithdraw(tester);
      expect(find.text('비밀번호를 입력해 주세요'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'abcd123!');
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, '탈퇴하기'));
      await tester.pumpAndSettle();

      expect(service.withdrawals.single.password, 'abcd123!');
      expect(find.text('ONBOARDING'), findsOneWidget);
    });

    testWidgets('카카오는 비밀번호 없이 탈퇴를 요청한다', (tester) async {
      final service = FakeSettingsService(kakao);
      await openSettings(tester, service);

      await confirmWithdraw(tester);

      expect(service.withdrawals.single.password, isNull);
      expect(find.text('ONBOARDING'), findsOneWidget);
    });

    testWidgets('카카오 재로그인을 취소하면 설정에 그대로 있다', (tester) async {
      final service = FakeSettingsService(kakao)..withdrawCompletes = false;
      await openSettings(tester, service);

      await confirmWithdraw(tester);

      expect(find.text('설정'), findsOneWidget);
      expect(find.text('ONBOARDING'), findsNothing);
    });

    testWidgets('실패하면 오류 문구를 보여주고 설정에 남는다', (tester) async {
      final service = FakeSettingsService(kakao)
        ..withdrawError = const SettingsException('본인 확인에 실패했어요.');
      await openSettings(tester, service);

      await confirmWithdraw(tester);

      expect(find.text('본인 확인에 실패했어요.'), findsOneWidget);
      expect(find.text('설정'), findsOneWidget);
    });

    testWidgets('탈퇴 요청 중에는 휴대폰 뒤로가기를 막고, 끝나면 온보딩으로 간다', (tester) async {
      final service = FakeSettingsService(kakao)..gate = Completer<void>();
      await openSettings(tester, service);

      await tester.tap(find.text('회원 탈퇴'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '탈퇴하기'));
      await tester.pump();

      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('ROOM'), findsNothing);

      service.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('ONBOARDING'), findsOneWidget);
    });

    testWidgets('팝업에서 취소하면 탈퇴하지 않는다', (tester) async {
      final service = FakeSettingsService(local);
      await openSettings(tester, service);

      await tester.tap(find.text('회원 탈퇴'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();

      expect(service.withdrawals, isEmpty);
    });
  });

  group('날씨 맞춤 배경', () {
    const member = SettingsAccount.member(nickname: '토글이', memberId: 7);
    const seoul = (
      province: '서울특별시',
      district: '종로구',
      lat: 37.5704,
      lon: 126.9816,
    );
    final weatherSwitch = find.byType(Switch);

    bool switchOn(WidgetTester tester) =>
        tester.widget<Switch>(weatherSwitch).value;

    Future<void> pick(WidgetTester tester, String hint, String item) async {
      await tester.tap(find.text(hint));
      await tester.pumpAndSettle();
      // 가나다순이라 아래쪽에 있는 지역은 목록을 내려야 보여요.
      final menu = find.byType(Scrollable).last;
      final target = find.descendant(of: menu, matching: find.text(item));
      await tester.scrollUntilVisible(target, 100, scrollable: menu);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Future<void> pickSeoulJongno(WidgetTester tester) async {
      await pick(tester, '시·도 선택', '서울특별시');
      await pick(tester, '시·군·구 선택', '종로구');
    }

    testWidgets('켜면 지역 바텀시트가 뜨고, 취소하면 꺼진 그대로다', (tester) async {
      final service = FakeSettingsService(member);
      await openSettings(tester, service);
      expect(find.text('앱 설정'), findsOneWidget);
      expect(switchOn(tester), isFalse);

      await tester.tap(weatherSwitch);
      await tester.pumpAndSettle();
      expect(find.text('날씨 지역 선택'), findsOneWidget);

      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();

      expect(find.text('날씨 지역 선택'), findsNothing);
      expect(switchOn(tester), isFalse);
      expect(service.weatherSaves, isEmpty);
    });

    testWidgets('지역을 골라 저장하면 켜지고 지역 이름이 보인다', (tester) async {
      final service = FakeSettingsService(member);
      await openSettings(tester, service);

      await tester.tap(weatherSwitch);
      await tester.pumpAndSettle();
      await pickSeoulJongno(tester);
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();

      expect(service.weatherSaves, [seoul]);
      expect(switchOn(tester), isTrue);
      expect(find.text('서울특별시 종로구'), findsOneWidget);
    });

    testWidgets('지역을 다 고르기 전에는 저장 버튼이 꺼져 있다', (tester) async {
      await openSettings(tester, FakeSettingsService(member));

      await tester.tap(weatherSwitch);
      await tester.pumpAndSettle();
      await pick(tester, '시·도 선택', '서울특별시');

      final save = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, '저장'),
      );
      expect(save.onPressed, isNull);
    });

    testWidgets('켜져 있을 때 끄면 저장된 지역을 지운다', (tester) async {
      final service = FakeSettingsService(member)..weatherRegion = seoul;
      await openSettings(tester, service);
      expect(switchOn(tester), isTrue);
      expect(find.text('서울특별시 종로구'), findsOneWidget);

      await tester.tap(weatherSwitch);
      await tester.pumpAndSettle();

      expect(service.weatherSaves, [null]);
      expect(switchOn(tester), isFalse);
    });

    testWidgets('저장에 실패하면 안내하고 꺼진 그대로다', (tester) async {
      final service = FakeSettingsService(member)
        ..weatherSaveError = const SettingsException('지역을 저장하지 못했어요.');
      await openSettings(tester, service);

      await tester.tap(weatherSwitch);
      await tester.pumpAndSettle();
      await pickSeoulJongno(tester);
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();

      expect(find.text('지역을 저장하지 못했어요.'), findsOneWidget);
      expect(switchOn(tester), isFalse);
    });
  });
}
