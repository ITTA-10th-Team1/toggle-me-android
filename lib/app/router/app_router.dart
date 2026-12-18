import '../../features/guide/presentation/tutorial_run.dart';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/app_notice.dart';
import '../../core/widgets/dev_placeholder_screen.dart';
import '../../features/auth/data/pending_consent_store.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/signup_screen.dart';
import '../../features/auth/presentation/terms_agreement_screen.dart';
import '../../features/auth/presentation/weather_region_screen.dart';
import '../../features/auth/data/models/onboarding_step.dart';
import '../../features/item/presentation/item_upload_screen.dart';
import '../../features/onboarding/presentation/guest_intro_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/onboarding/presentation/member_setup_screen.dart';
import '../../features/room/presentation/room_screen.dart';
import '../../features/room/presentation/room_mood_hashtags.dart';
import '../../features/room/presentation/room_presentation_config.dart';
import '../../features/room/presentation/member_room_screen.dart';
import '../../features/social/presentation/friend_list_screen.dart';
import '../../features/social/presentation/widgets/share_taste_dialog.dart';
import '../../features/feed/presentation/feed_screen.dart';
import '../../features/item_detail/presentation/item_detail_screen.dart';
import '../../features/guide/presentation/usage_guide_screen.dart';
import '../../features/mypage/data/models/my_page_data.dart';
import '../../features/mypage/presentation/hashtag_cloud_screen.dart';
import '../../features/mypage/presentation/my_page_screen.dart';
import '../../features/settings/data/policy_documents.dart';
import '../../features/settings/presentation/password_change_screen.dart';
import '../../features/settings/presentation/policy_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import 'app_routes.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: const bool.fromEnvironment('ROOM_DEMO_ENTRY')
      ? AppRoutes.room
      : AppRoutes.onboarding,

  routes: [
    GoRoute(
      path: AppRoutes.onboarding,
      builder: (context, state) => const OnboardingScreen(resumeSession: true),
    ),

    GoRoute(
      path: AppRoutes.guestIntro,
      builder: (context, state) => const GuestIntroScreen(),
    ),

    GoRoute(
      path: AppRoutes.login,
      builder: (context, state) => LoginScreen(
        onAuthenticated: (response) async {
          final needsConsent =
              response.onboardingStep == OnboardingStep.profile;
          // 앱을 껐다 켜도 동의를 건너뛰지 못하게 기기에 표시를 남겨요.
          const consent = PendingConsentStore();
          await (needsConsent ? consent.markPending() : consent.clear());
          if (!context.mounted) return;
          context.go(switch (response.onboardingStep) {
            OnboardingStep.done => AppRoutes.room,
            // 카카오·구글 첫 로그인은 서버가 자동 가입시켜요. 프로필 설정 전에 약관 동의를 받아요.
            // (자체 계정은 가입 전에 이미 동의했어요)
            OnboardingStep.profile => AppRoutes.loginTermsAgreement,
            _ => AppRoutes.memberSetup,
          });
        },
      ),
    ),

    GoRoute(
      path: AppRoutes.memberSetup,
      // 온보딩·메인 방 화면은 가입이 덜 끝난 계정을 바로 여기로 보내요.
      // 약관 동의 전이면 동의 화면으로 돌려보내요. (앱 재실행·웹 뒤로가기로 건너뛰기 방지)
      redirect: (context, state) =>
          const PendingConsentStore().redirectIfPending(),
      builder: (context, state) => const MemberSetupScreen(autoStart: true),
    ),

    GoRoute(
      path: AppRoutes.termsAgreement,
      builder: (context, state) => TermsAgreementScreen(
        purpose: state.uri.queryParameters['after'] == 'login'
            ? TermsPurpose.afterLogin
            : TermsPurpose.localSignup,
      ),
    ),

    GoRoute(
      path: AppRoutes.weatherRegion,
      builder: (context, state) => WeatherRegionScreen(
        purpose: state.uri.queryParameters['for'] == 'guest'
            ? WeatherRegionPurpose.guest
            : WeatherRegionPurpose.signup,
      ),
    ),

    GoRoute(
      path: AppRoutes.signup,
      builder: (context, state) => const SignupScreen(),
    ),

    // 실제 메인 3D 방 화면
    GoRoute(
      path: AppRoutes.room,
      builder: (context, state) {
        final guest = state.uri.queryParameters['guest'] == '1';
        const demo = bool.fromEnvironment('ROOM_DEMO_ENTRY');

        if (!guest && !demo) {
          return const MemberRoomScreen();
        }

        final moodHashtags = demo
            ? RoomPresentationConfig.moodHashtags
            : const <RoomMoodHashtag>[];
        void openRecording() =>
            context.push(guest ? AppRoutes.login : AppRoutes.itemCreate);

        return RoomScreen(
          useGuestWeather: guest,
          moodHashtags: moodHashtags,
          onFurnitureTap: (category) {
            if (guest) {
              context.push(AppRoutes.login);
              return;
            }

            final furnitureTypeId = category == 'mirror'
                ? 1
                : category == 'fridge'
                ? 2
                : null;

            if (furnitureTypeId == null) return;

            context.push(
              Uri(
                path: AppRoutes.items,
                queryParameters: {
                  'furnitureTypeId': furnitureTypeId.toString(),
                },
              ).toString(),
            );
          },
          onProfile: () => context.push(AppRoutes.mypage),
          onLogout: () => context.go(AppRoutes.login),
          onGuide: () => showUsageGuide(context),
          onRecord: openRecording,
          onShare: () => showShareTasteDialog(
            context,
            tags: moodHashtags.map((tag) => tag.text).toList(),
            onRecord: openRecording,
          ),
          onCategory: (category) {
            showAppNotice(context, '$category 기능은 준비 중입니다.');
          },
        );
      },
    ),

    GoRoute(
      path: AppRoutes.items,
      builder: (context, state) {
        final id = int.tryParse(
          state.uri.queryParameters['furnitureTypeId'] ?? '',
        );
        if (id == null || id <= 0) return _invalidLink(context);
        return FeedScreen(
          tutorial: state.extra is TutorialRun
              ? state.extra as TutorialRun
              : null,
          key: ValueKey(id),
          furnitureTypeId: id,
        );
      },
    ),

    GoRoute(
      path: AppRoutes.itemCreate,
      builder: (context, state) => ItemUploadScreen(
        tutorial: state.extra is TutorialRun
            ? state.extra as TutorialRun
            : null,
      ),
    ),

    GoRoute(
      path: AppRoutes.itemDetail,
      builder: (context, state) {
        final itemId = int.tryParse(state.pathParameters['itemId'] ?? '');
        if (itemId == null || itemId <= 0) return _invalidLink(context);
        return ItemDetailScreen(
          tutorial: state.extra is TutorialRun
              ? state.extra as TutorialRun
              : null,
          key: ValueKey(itemId),
          itemId: itemId,
        );
      },
    ),

    // 핀보드 연결 끊기(임시)
    /*
    GoRoute(
      path: AppRoutes.pinboard,
      builder: (context, state) => const PinboardScreen(),
    ),
    */
    GoRoute(
      path: AppRoutes.guestbook,
      builder: (context, state) =>
          const DevPlaceholderScreen(title: '방명록', description: '방명록 기능 준비 중'),
    ),

    GoRoute(
      path: AppRoutes.shop,
      builder: (context, state) => const DevPlaceholderScreen(
        title: '아이템 상점',
        description: '아이템 상점 기능 준비 중',
      ),
    ),

    GoRoute(
      path: AppRoutes.calendar,
      builder: (context, state) => const DevPlaceholderScreen(
        title: '월별무드 캘린더',
        description: '캘린더 기능 준비 중',
      ),
    ),

    GoRoute(
      path: AppRoutes.social,
      builder: (context, state) => const FriendListScreen(),
    ),

    GoRoute(
      path: AppRoutes.mypage,
      builder: (context, state) => MyPageScreen(
        fromSettings: state.uri.queryParameters['from'] == 'settings',
      ),
    ),

    GoRoute(
      path: AppRoutes.mypageHashtags,
      builder: (context, state) {
        // 마이페이지에서 이미 불러온 태그를 넘겨받아요. 없으면 화면이 직접 불러와요.
        final extra = state.extra;
        return HashtagCloudScreen(tags: extra is List<TagCount> ? extra : null);
      },
    ),

    GoRoute(
      path: AppRoutes.settings,
      builder: (context, state) => const SettingsScreen(),
    ),

    GoRoute(
      path: AppRoutes.settingsPassword,
      builder: (context, state) => const PasswordChangeScreen(),
    ),

    GoRoute(
      path: AppRoutes.settingsTerms,
      builder: (context, state) => const PolicyScreen(document: termsOfService),
    ),

    GoRoute(
      path: AppRoutes.settingsPrivacy,
      builder: (context, state) => const PolicyScreen(document: privacyPolicy),
    ),

    GoRoute(
      path: AppRoutes.notifications,
      builder: (context, state) =>
          const DevPlaceholderScreen(title: '알림', description: '알림 기능 준비 중'),
    ),
  ],

  errorBuilder: (context, state) => Scaffold(
    appBar: AppBar(title: const Text('오류')),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 64),
            const SizedBox(height: 16),
            const Text('404 - 페이지를 찾을 수 없습니다.', textAlign: TextAlign.center),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => context.go(AppRoutes.room),
              child: const Text('3D 방으로 돌아가기'),
            ),
          ],
        ),
      ),
    ),
  ),
);

Widget _invalidLink(BuildContext context) => Scaffold(
  body: Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('잘못된 기록 주소예요. 방에서 다시 선택해 주세요.'),
        TextButton(
          onPressed: () => context.go(AppRoutes.room),
          child: const Text('내 방으로'),
        ),
      ],
    ),
  ),
);
