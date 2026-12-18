import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toggle_me/app/app.dart';
import 'package:toggle_me/app/router/app_router.dart';
import 'package:toggle_me/app/router/app_routes.dart';
import 'package:toggle_me/features/auth/data/consent_store.dart';

/// 실제 앱 라우터로 약관 동의·날씨 지역 경로가 이어지는지 확인해요.
void main() {
  const store = ConsentStore();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    appRouter.go(AppRoutes.onboarding);
  });

  Future<void> openApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ToggleMeApp());
    await tester.pumpAndSettle();
  }

  group('동의 표시', () {
    test('동의 표시가 있어야 통과하고, 없거나 지우면 약관 화면으로 보낸다', () async {
      expect(await store.redirectUnlessAgreed('/terms'), '/terms');

      await store.markAgreed();
      expect(await store.redirectUnlessAgreed('/terms'), isNull);

      await store.revoke();
      expect(await store.redirectUnlessAgreed('/terms'), '/terms');
    });

    testWidgets('동의 표시가 없으면 회원 설정 경로가 약관 동의 화면으로 바뀐다 (앱 재실행 건너뛰기 방지)', (
      tester,
    ) async {
      await openApp(tester);

      // 온보딩·메인 방 화면이 가입이 덜 끝난 계정을 보내는 경로예요.
      appRouter.go(AppRoutes.memberSetup);
      await tester.pumpAndSettle();

      expect(
        appRouter.routeInformationProvider.value.uri.toString(),
        AppRoutes.loginTermsAgreement,
      );
      expect(find.text('토글미를 시작하려면\n아래 내용에 동의해주세요'), findsOneWidget);
    });

    testWidgets('/signup으로 바로 들어와도 동의 전이면 약관 동의 화면으로 간다', (tester) async {
      await openApp(tester);

      appRouter.go(AppRoutes.signup);
      await tester.pumpAndSettle();

      expect(
        appRouter.routeInformationProvider.value.uri.path,
        AppRoutes.termsAgreement,
      );
    });

    testWidgets('동의했으면 /signup에 그대로 들어간다', (tester) async {
      await store.markAgreed();
      await openApp(tester);

      appRouter.go(AppRoutes.signup);
      await tester.pumpAndSettle();

      expect(
        appRouter.routeInformationProvider.value.uri.path,
        AppRoutes.signup,
      );
    });
  });

  group('경로 연결', () {
    testWidgets('로그인 화면 [회원가입] → 약관 동의 → [동의하고 시작하기] → 회원가입', (tester) async {
      await openApp(tester);
      appRouter.go(AppRoutes.login);
      await tester.pumpAndSettle();

      final signUp = find.widgetWithText(TextButton, '회원가입');
      await tester.ensureVisible(signUp);
      await tester.tap(signUp);
      await tester.pumpAndSettle();
      expect(
        appRouter.routeInformationProvider.value.uri.path,
        AppRoutes.termsAgreement,
      );

      await tester.tap(find.text('전체 동의하기'));
      await tester.pump();
      await tester.tap(find.text('동의하고 시작하기'));
      await tester.pumpAndSettle();

      expect(
        appRouter.routeInformationProvider.value.uri.path,
        AppRoutes.signup,
      );
    });

    testWidgets('비회원 안내 [비회원으로 계속하기] → 비회원 날씨 지역 화면', (tester) async {
      await openApp(tester);
      appRouter.go(AppRoutes.guestIntro);
      await tester.pumpAndSettle();

      await tester.tap(find.text('비회원으로 계속하기'));
      await tester.pumpAndSettle();

      expect(
        appRouter.routeInformationProvider.value.uri.toString(),
        AppRoutes.guestWeatherRegion,
      );
      expect(find.text('비회원도 날씨를 볼 수 있어요.'), findsOneWidget);
    });
  });
}
