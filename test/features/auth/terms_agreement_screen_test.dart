import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toggle_me/app/router/app_routes.dart';
import 'package:toggle_me/features/auth/data/consent_terms.dart';
import 'package:toggle_me/features/auth/data/consent_store.dart';
import 'package:toggle_me/features/auth/presentation/terms_agreement_screen.dart';
import 'package:toggle_me/features/auth/presentation/widgets/primary_button.dart';

void main() {
  late int logoutCount;

  const consent = ConsentStore();

  setUp(() {
    logoutCount = 0;
    SharedPreferences.setMockInitialValues({});
    SignupConsent.clear();
  });

  /// 로그인 화면 → 약관 동의로 들어온 상태의 작은 앱
  Future<void> openTerms(
    WidgetTester tester,
    TermsPurpose purpose, {
    ConsentStore consentStore = const ConsentStore(),
  }) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Widget page(String text) => Scaffold(body: Text(text));
    final router = GoRouter(
      initialLocation: AppRoutes.login,
      routes: [
        GoRoute(path: AppRoutes.login, builder: (_, _) => page('LOGIN')),
        GoRoute(
          path: AppRoutes.termsAgreement,
          builder: (_, _) => TermsAgreementScreen(
            purpose: purpose,
            logout: () async => logoutCount++,
            consentStore: consentStore,
          ),
        ),
        GoRoute(path: AppRoutes.signup, builder: (_, _) => page('SIGNUP')),
        GoRoute(
          path: AppRoutes.weatherRegion,
          builder: (_, _) => page('WEATHER_REGION'),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    router.push(AppRoutes.termsAgreement);
    await tester.pumpAndSettle();
  }

  bool startEnabled(WidgetTester tester) =>
      tester.widget<PrimaryButton>(find.byType(PrimaryButton)).onPressed !=
      null;

  /// 항목 줄은 주황 '(필수) '와 문구가 한 글 안에 섞여 있어요.
  Finder item(ConsentItem item) =>
      find.text('(필수) ${item.label}', findRichText: true);

  testWidgets('처음에는 아무것도 체크되지 않아 시작 버튼이 꺼져 있다', (tester) async {
    await openTerms(tester, TermsPurpose.localSignup);

    expect(find.text('토글미를 시작하려면\n아래 내용에 동의해주세요'), findsOneWidget);
    for (final consent in ConsentItem.values) {
      expect(item(consent), findsOneWidget);
    }
    expect(startEnabled(tester), isFalse);
  });

  testWidgets('전체 동의하면 버튼이 켜지고, 하나를 풀면 다시 꺼진다', (tester) async {
    await openTerms(tester, TermsPurpose.localSignup);

    await tester.tap(find.text('전체 동의하기'));
    await tester.pump();
    expect(startEnabled(tester), isTrue);
    expect(find.byIcon(Icons.check_circle), findsNWidgets(5));

    await tester.tap(item(ConsentItem.age));
    await tester.pump();
    expect(startEnabled(tester), isFalse);
    // 전체 동의 표시도 같이 꺼져요.
    expect(find.byIcon(Icons.check_circle), findsNWidgets(3));
  });

  testWidgets('항목을 하나씩 모두 체크해도 버튼이 켜진다', (tester) async {
    await openTerms(tester, TermsPurpose.localSignup);

    for (final consent in ConsentItem.values) {
      await tester.tap(item(consent));
      await tester.pump();
    }

    expect(startEnabled(tester), isTrue);
  });

  testWidgets('자체 가입: 동의하고 시작하면 회원가입 화면으로 간다', (tester) async {
    await openTerms(tester, TermsPurpose.localSignup);

    await tester.tap(find.text('전체 동의하기'));
    await tester.pump();
    await tester.tap(find.text('동의하고 시작하기'));
    await tester.pumpAndSettle();

    expect(find.text('SIGNUP'), findsOneWidget);
    // 자체 가입 동의는 이번 가입 흐름에만 남고, 기기에는 저장하지 않아요. (PR #18 리뷰)
    expect(SignupConsent.isAgreed, isTrue);
    expect(await consent.isAgreed(), isFalse);
  });

  testWidgets('동의 표시를 저장하지 못하면 안내하고 화면에 남는다', (tester) async {
    await openTerms(
      tester,
      TermsPurpose.afterLogin,
      consentStore: const _FailingConsentStore(),
    );

    await tester.tap(find.text('전체 동의하기'));
    await tester.pump();
    await tester.tap(find.text('동의하고 시작하기'));
    await tester.pumpAndSettle();

    expect(find.text('WEATHER_REGION'), findsNothing);
    expect(find.text('동의 내용을 저장하지 못했어요. 다시 시도해 주세요.'), findsOneWidget);
  });

  testWidgets('자체 가입: 뒤로가기는 로그아웃 없이 로그인 화면으로 간다', (tester) async {
    SignupConsent.agree(); // 가입 화면에서 약관으로 돌아온 경우
    await openTerms(tester, TermsPurpose.localSignup);

    await tester.tap(find.byTooltip('뒤로가기'));
    await tester.pumpAndSettle();

    expect(find.text('LOGIN'), findsOneWidget);
    expect(logoutCount, 0);
    expect(SignupConsent.isAgreed, isFalse); // 가입을 그만뒀어요
  });

  group('로그인 후 동의 (카카오·구글 첫 로그인)', () {
    testWidgets('동의하고 시작하면 가입 마지막 단계(날씨 지역)로 간다', (tester) async {
      await openTerms(tester, TermsPurpose.afterLogin);

      await tester.tap(find.text('전체 동의하기'));
      await tester.pump();
      await tester.tap(find.text('동의하고 시작하기'));
      await tester.pumpAndSettle();

      expect(find.text('WEATHER_REGION'), findsOneWidget);
      expect(logoutCount, 0);
      // '동의함' 표시가 남아서 회원 설정으로 갈 수 있어요.
      expect(await consent.isAgreed(), isTrue);
    });

    testWidgets('휴대폰 뒤로가기로 나가면 로그아웃하고 로그인 화면으로 간다', (tester) async {
      await consent.markAgreed();
      await openTerms(tester, TermsPurpose.afterLogin);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(logoutCount, 1);
      expect(await consent.isAgreed(), isFalse);
      expect(find.text('LOGIN'), findsOneWidget);
    });
  });

  group('약관 상세', () {
    testWidgets('> 를 눌러 상세를 보고 [확인]을 누르면 그 항목이 체크된다', (tester) async {
      await openTerms(tester, TermsPurpose.localSignup);

      await tester.tap(find.byTooltip('개인정보 수집·이용 동의 자세히 보기'));
      await tester.pumpAndSettle();
      expect(find.text('개인정보 수집·이용 동의 (필수)'), findsOneWidget);
      expect(find.text('자체 계정 가입'), findsOneWidget);

      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();

      expect(find.text('토글미를 시작하려면\n아래 내용에 동의해주세요'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
    });

    testWidgets('상세에서 ←로 나오면 체크하지 않는다', (tester) async {
      await openTerms(tester, TermsPurpose.localSignup);

      await tester.tap(find.byTooltip('개인정보 국외 이전 동의 자세히 보기'));
      await tester.pumpAndSettle();
      expect(find.text('Google LLC'), findsOneWidget);

      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.check_circle), findsNothing);
    });

    testWidgets('서비스 이용약관 상세는 약관 조항을 보여준다', (tester) async {
      await openTerms(tester, TermsPurpose.localSignup);

      await tester.tap(find.byTooltip('서비스 이용약관 동의 자세히 보기'));
      await tester.pumpAndSettle();

      expect(find.text('서비스 이용약관 (필수)'), findsOneWidget);
      expect(find.text('제1조 (목적)'), findsOneWidget);
    });

    testWidgets('나이 항목은 만 18세 이상을 묻는다', (tester) async {
      await openTerms(tester, TermsPurpose.localSignup);

      expect(find.textContaining('만 18세 이상입니다'), findsOneWidget);
      expect(find.textContaining('만 14세'), findsNothing);
    });

    test('만 18세 항목만 상세가 없다', () {
      expect(ConsentItem.age.detail, isNull);
      for (final consent in ConsentItem.values.skip(1)) {
        expect(consent.detail, isNotNull);
      }
    });
  });
}

/// 기기 저장에 실패하는 동의 표시
class _FailingConsentStore extends ConsentStore {
  const _FailingConsentStore();

  @override
  Future<void> markAgreed() async => throw const ConsentStoreException();
}
