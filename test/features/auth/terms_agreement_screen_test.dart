import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toggle_me/app/router/app_routes.dart';
import 'package:toggle_me/core/network/member_api.dart';
import 'package:toggle_me/features/auth/data/consent_terms.dart';
import 'package:toggle_me/features/auth/data/consent_store.dart';
import 'package:toggle_me/features/auth/presentation/terms_agreement_screen.dart';
import 'package:toggle_me/features/auth/presentation/widgets/primary_button.dart';

import 'fake_consent_service.dart';

void main() {
  late int logoutCount;
  late FakeConsentService consents;

  const consent = ConsentStore();

  setUp(() {
    logoutCount = 0;
    consents = FakeConsentService();
    SharedPreferences.setMockInitialValues({});
    SignupConsent.clear();
  });

  /// 로그인 화면 → 약관 동의로 들어온 상태의 작은 앱
  Future<void> openTerms(
    WidgetTester tester,
    TermsPurpose purpose, {
    TermsNext next = TermsNext.weather,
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
            next: next,
            logout: () async => logoutCount++,
            consentStore: consentStore,
            consents: consents,
          ),
        ),
        GoRoute(path: AppRoutes.signup, builder: (_, _) => page('SIGNUP')),
        GoRoute(
          path: AppRoutes.weatherRegion,
          builder: (_, _) => page('WEATHER_REGION'),
        ),
        GoRoute(path: AppRoutes.room, builder: (_, _) => page('ROOM')),
        GoRoute(
          path: AppRoutes.memberSetup,
          builder: (_, _) => page('MEMBER_SETUP'),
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

  /// 항목 줄은 '(필수) '·'(선택) '과 문구가 한 글 안에 섞여 있어요.
  Finder item(ConsentItem item) => find.text(
    '${item.isRequired ? '(필수)' : '(선택)'} ${item.label}',
    findRichText: true,
  );

  Future<void> agreeAllAndStart(WidgetTester tester) async {
    await tester.tap(find.text('전체 동의하기'));
    await tester.pump();
    await tester.tap(find.text('동의하고 시작하기'));
    await tester.pumpAndSettle();
  }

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
    expect(find.byIcon(Icons.check_circle), findsNWidgets(6));

    await tester.tap(item(ConsentItem.age));
    await tester.pump();
    expect(startEnabled(tester), isFalse);
    // 전체 동의 표시도 같이 꺼져요.
    expect(find.byIcon(Icons.check_circle), findsNWidgets(4));
  });

  testWidgets('필수 항목만 체크해도 버튼이 켜진다 (AI 사진 분석은 선택)', (tester) async {
    await openTerms(tester, TermsPurpose.localSignup);

    for (final consent in ConsentItem.values.where((c) => c.isRequired)) {
      await tester.tap(item(consent));
      await tester.pump();
    }

    expect(startEnabled(tester), isTrue);
    // 선택 항목이 남아서 전체 동의 표시는 꺼져 있어요.
    expect(find.byIcon(Icons.check_circle), findsNWidgets(4));
  });

  testWidgets('AI 사진 분석만 체크하면 버튼이 꺼져 있다', (tester) async {
    await openTerms(tester, TermsPurpose.localSignup);

    await tester.tap(item(ConsentItem.aiPhoto));
    await tester.pump();

    expect(startEnabled(tester), isFalse);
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
    expect(SignupConsent.aiPhoto, isTrue);
    expect(await consent.isAgreed(), isFalse);
    // 아직 계정이 없어서 서버에는 가입을 마칠 때 저장해요.
    expect(consents.agreeCalls, isEmpty);
  });

  testWidgets('자체 가입: AI 사진 분석을 빼고 동의하면 그것도 기억한다', (tester) async {
    await openTerms(tester, TermsPurpose.localSignup);

    await tester.tap(find.text('전체 동의하기'));
    await tester.pump();
    await tester.tap(item(ConsentItem.aiPhoto));
    await tester.pump();
    await tester.tap(find.text('동의하고 시작하기'));
    await tester.pumpAndSettle();

    expect(find.text('SIGNUP'), findsOneWidget);
    expect(SignupConsent.aiPhoto, isFalse);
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

  group('로그인 후 동의', () {
    testWidgets('동의하고 시작하면 서버에 저장하고 가입 마지막 단계(날씨 지역)로 간다', (tester) async {
      await openTerms(tester, TermsPurpose.afterLogin);

      await agreeAllAndStart(tester);

      expect(consents.agreeCalls, [true]);
      expect(find.text('WEATHER_REGION'), findsOneWidget);
      expect(logoutCount, 0);
    });

    testWidgets('AI 사진 분석을 빼면 필수 동의만 저장한다', (tester) async {
      await openTerms(tester, TermsPurpose.afterLogin);

      for (final consent in ConsentItem.values.where((c) => c.isRequired)) {
        await tester.tap(item(consent));
        await tester.pump();
      }
      await tester.tap(find.text('동의하고 시작하기'));
      await tester.pumpAndSettle();

      expect(consents.agreeCalls, [false]);
    });

    testWidgets('가입을 마친 회원은 동의하면 마이홈으로 간다', (tester) async {
      await openTerms(tester, TermsPurpose.afterLogin, next: TermsNext.room);

      await agreeAllAndStart(tester);

      expect(find.text('ROOM'), findsOneWidget);
    });

    testWidgets('가입이 덜 끝난 회원은 동의하면 회원 설정으로 간다', (tester) async {
      await openTerms(tester, TermsPurpose.afterLogin, next: TermsNext.setup);

      await agreeAllAndStart(tester);

      expect(find.text('MEMBER_SETUP'), findsOneWidget);
    });

    testWidgets('서버가 거절하면 그 문장을 보여주고 화면에 남는다', (tester) async {
      consents.error = const MemberApiException('X', '잠시 후 다시 시도해 주세요.');
      await openTerms(tester, TermsPurpose.afterLogin);

      await agreeAllAndStart(tester);

      expect(find.text('WEATHER_REGION'), findsNothing);
      expect(find.text('잠시 후 다시 시도해 주세요.'), findsOneWidget);
      expect(startEnabled(tester), isTrue); // 다시 시도할 수 있어요
    });

    testWidgets('동의 표시를 저장하지 못하면 안내하고 화면에 남는다', (tester) async {
      consents.error = const ConsentStoreException();
      await openTerms(tester, TermsPurpose.afterLogin);

      await agreeAllAndStart(tester);

      expect(find.text('WEATHER_REGION'), findsNothing);
      expect(find.text('동의 내용을 저장하지 못했어요. 다시 시도해 주세요.'), findsOneWidget);
    });

    test('동의 후 갈 곳이 주소에 담긴다', () {
      expect(
        TermsNext.termsRoute(TermsNext.weather),
        AppRoutes.loginTermsAgreement,
      );
      expect(
        TermsNext.termsRoute(TermsNext.room),
        '${AppRoutes.loginTermsAgreement}&next=room',
      );
      expect(TermsNext.parse('room'), TermsNext.room);
      expect(TermsNext.parse('setup'), TermsNext.setup);
      expect(TermsNext.parse(null), TermsNext.weather);
      expect(TermsNext.parse('../etc'), TermsNext.weather);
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

    testWidgets('AI 사진 분석 상세는 선택 동의라고 알려준다', (tester) async {
      await openTerms(tester, TermsPurpose.localSignup);

      await tester.tap(find.byTooltip('AI 사진 분석 동의 자세히 보기'));
      await tester.pumpAndSettle();

      expect(find.text('AI 사진 분석 동의 (선택)'), findsOneWidget);
      expect(find.textContaining('동의하지 않아도 토글미를 이용할 수 있어요.'), findsOneWidget);
      // 선택 동의로 보내는 건 사진뿐이고, 태그·유튜브 추천은 필수 동의로 처리된다고 알려요. (PR #32 리뷰)
      expect(find.text('기록 사진'), findsOneWidget);
      expect(find.textContaining('개인정보 국외 이전 동의에 따라 처리돼요.'), findsOneWidget);
    });

    test('만 18세 항목만 상세가 없다', () {
      expect(ConsentItem.age.detail, isNull);
      for (final consent in ConsentItem.values.skip(1)) {
        expect(consent.detail, isNotNull);
      }
    });
  });
}
