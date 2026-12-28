import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:toggle_me/app/router/app_routes.dart';
import 'package:toggle_me/features/guide/presentation/tutorial_run.dart';
import 'package:toggle_me/features/mypage/data/models/my_page_data.dart';
import 'package:toggle_me/features/mypage/data/models/my_profile.dart';
import 'package:toggle_me/features/mypage/data/my_page_service.dart';
import 'package:toggle_me/features/mypage/presentation/hashtag_cloud_screen.dart';
import 'package:toggle_me/features/mypage/presentation/my_page_screen.dart';
import 'package:toggle_me/features/mypage/presentation/profile_edit_screen.dart';

import 'fake_profile_edit_service.dart';

/// 서버 대신 정해진 값을 돌려주는 가짜 서비스
class _FakeMyPageService implements MyPageService {
  _FakeMyPageService(this.data);

  MyPageData data;
  Object? error;
  int loadCount = 0;

  @override
  Future<MyPageData> load() async {
    loadCount++;
    final error = this.error;
    if (error != null) throw error;
    return data;
  }
}

MyPageData _data({int tagCount = 12, String? profileImageUrl}) => MyPageData(
  nickname: '토글이',
  profileImageUrl: profileImageUrl,
  tags: [for (var i = 0; i < tagCount; i++) TagCount('태그$i', tagCount - i)],
  categories: const [
    FurnitureRecordCount(label: '냉장고', count: 12, furnitureTypeId: 2),
    FurnitureRecordCount(label: '거울', count: 5, furnitureTypeId: 1),
    FurnitureRecordCount(label: '책상', count: 3, furnitureTypeId: 3),
    FurnitureRecordCount(label: '화장대', count: 0),
    FurnitureRecordCount(label: 'TV', count: 0),
    FurnitureRecordCount(label: '상자', count: 0),
  ],
  totalRecords: 20,
);

void main() {
  /// 홈(ROOM) → 마이페이지로 들어온 상태의 작은 앱
  Future<void> openMyPage(
    WidgetTester tester,
    MyPageService service, {
    FakeProfileEditService? profile,
    String location = AppRoutes.mypage,
  }) async {
    final profileService = profile ?? FakeProfileEditService();
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: AppRoutes.room,
      routes: [
        GoRoute(
          path: AppRoutes.room,
          builder: (context, state) => Scaffold(
            body: Text(
              state.extra is TutorialReplayRequest ? 'ROOM GUIDE' : 'ROOM',
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.mypage,
          builder: (context, state) => MyPageScreen(
            service: service,
            fromSettings: state.uri.queryParameters['from'] == 'settings',
          ),
        ),
        GoRoute(
          path: AppRoutes.settings,
          builder: (context, state) => const Scaffold(body: Text('SETTINGS')),
        ),
        GoRoute(
          path: AppRoutes.mypageHashtags,
          builder: (context, state) {
            final extra = state.extra;
            return HashtagCloudScreen(
              tags: extra is List<TagCount> ? extra : null,
              service: service,
            );
          },
        ),
        GoRoute(
          path: AppRoutes.mypageProfile,
          builder: (context, state) => ProfileEditScreen(
            initialProfile: state.extra as MyProfile?,
            service: profileService,
          ),
        ),
        GoRoute(
          path: AppRoutes.items,
          builder: (context, state) => Scaffold(
            body: Text('ITEMS ${state.uri.queryParameters['furnitureTypeId']}'),
          ),
        ),
        GoRoute(
          path: AppRoutes.login,
          builder: (context, state) => const Scaffold(body: Text('LOGIN')),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    router.push(location);
    await tester.pumpAndSettle();
  }

  group('마이페이지', () {
    for (final location in [AppRoutes.mypage, AppRoutes.mypageFromSettings]) {
      testWidgets('튜토리얼 다시 보기는 방에 실습 재시작을 요청한다: $location', (tester) async {
        await openMyPage(
          tester,
          _FakeMyPageService(_data()),
          location: location,
        );

        await tester.ensureVisible(find.text('튜토리얼 다시 보기'));
        await tester.tap(find.text('튜토리얼 다시 보기'));
        await tester.pumpAndSettle();

        expect(find.text('ROOM GUIDE'), findsOneWidget);
      });
    }

    testWidgets('닉네임, 해시태그 10개, 기록 수를 보여준다', (tester) async {
      await openMyPage(tester, _FakeMyPageService(_data()));

      expect(find.text('마이페이지'), findsOneWidget);
      expect(find.text('토글이'), findsOneWidget);
      expect(find.text('#태그0'), findsOneWidget);
      expect(find.text('#태그9'), findsOneWidget);
      expect(find.text('#태그10'), findsNothing); // 11번째부터는 전체보기에서
      expect(find.text('총 20개'), findsOneWidget);
      expect(find.text('냉장고'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('상자'), findsOneWidget);
    });

    testWidgets('뒤로가기를 누르면 홈으로 돌아간다', (tester) async {
      await openMyPage(tester, _FakeMyPageService(_data()));

      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();

      expect(find.text('ROOM'), findsOneWidget);
    });

    testWidgets('전체보기를 누르면 해시태그 화면에서 전부 보여준다', (tester) async {
      final service = _FakeMyPageService(_data());
      await openMyPage(tester, service);

      await tester.tap(find.text('전체보기 ›'));
      await tester.pumpAndSettle();

      expect(find.text('내 취향 해시태그'), findsOneWidget);
      expect(find.text('총 12개'), findsOneWidget);
      expect(find.text('#태그11'), findsOneWidget);
      expect(service.loadCount, 1); // 이미 받은 태그를 넘겨서 다시 불러오지 않아요.

      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();
      expect(find.text('마이페이지'), findsOneWidget);
    });

    testWidgets('[편집]으로 프로필 편집에 가고, 저장하고 오면 다시 불러온다', (tester) async {
      final service = _FakeMyPageService(_data());
      final profile = FakeProfileEditService();
      await openMyPage(tester, service, profile: profile);
      expect(service.loadCount, 1);

      await tester.tap(find.text('편집'));
      await tester.pumpAndSettle();
      expect(find.text('프로필 편집'), findsOneWidget);
      // 마이페이지의 닉네임을 넘겨받아요.
      expect(find.widgetWithText(TextField, '토글이'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '토글러');
      await tester.pump();
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();

      expect(profile.savedNicknames, ['토글러']);
      expect(find.text('마이페이지'), findsOneWidget);
      expect(service.loadCount, 2);
    });

    testWidgets('프로필 사진이 있으면 카드에 보여주고, 편집 화면에도 넘겨준다', (tester) async {
      const url = 'https://example.test/profile/me.jpg';
      Finder photo() => find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is NetworkImage &&
            (w.image as NetworkImage).url == url,
      );
      await openMyPage(tester, _FakeMyPageService(_data(profileImageUrl: url)));
      expect(photo(), findsOneWidget);

      await tester.tap(find.text('편집'));
      await tester.pumpAndSettle();
      expect(find.text('프로필 편집'), findsOneWidget);
      expect(photo(), findsOneWidget);
    });

    testWidgets('프로필 사진이 없으면 기본 이미지를 보여준다', (tester) async {
      await openMyPage(tester, _FakeMyPageService(_data()));
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('가구 칸을 누르면 그 가구의 모아보기로 이동한다', (tester) async {
      await openMyPage(tester, _FakeMyPageService(_data()));

      await tester.tap(find.byKey(const ValueKey('category_냉장고')));
      await tester.pumpAndSettle();

      expect(find.text('ITEMS 2'), findsOneWidget);
    });

    testWidgets('서버에 없는 가구 칸은 준비 중 안내만 띄운다', (tester) async {
      await openMyPage(tester, _FakeMyPageService(_data()));

      await tester.tap(find.byKey(const ValueKey('category_화장대')));
      await tester.pump();

      expect(find.text('화장대 기록은 준비 중이에요.'), findsOneWidget);
      expect(find.text('마이페이지'), findsOneWidget);
    });

    testWidgets('해시태그가 없으면 안내 문구를 보여주고 전체보기를 숨긴다', (tester) async {
      await openMyPage(tester, _FakeMyPageService(_data(tagCount: 0)));

      expect(find.text('아직 기록한 해시태그가 없어요.'), findsOneWidget);
      expect(find.text('전체보기 ›'), findsNothing);
    });

    testWidgets('불러오기에 실패하면 다시 시도할 수 있다', (tester) async {
      final service = _FakeMyPageService(_data())
        ..error = const MyPageException();
      await openMyPage(tester, service);

      expect(find.text('정보를 불러오지 못했어요.'), findsOneWidget);

      service.error = null;
      await tester.tap(find.text('다시 시도'));
      await tester.pumpAndSettle();

      expect(find.text('토글이'), findsOneWidget);
      expect(service.loadCount, 2);
    });

    testWidgets('비회원이면 로그인 안내를 보여준다', (tester) async {
      final service = _FakeMyPageService(_data())
        ..error = const MyPageLoginRequiredException();
      await openMyPage(tester, service);

      expect(find.text('로그인하면 마이페이지를 볼 수 있어요.'), findsOneWidget);

      await tester.tap(find.text('로그인하기'));
      await tester.pumpAndSettle();

      expect(find.text('LOGIN'), findsOneWidget);
    });

    testWidgets('홈에서 들어오면 설정 버튼으로 설정 화면에 간다', (tester) async {
      await openMyPage(tester, _FakeMyPageService(_data()));

      await tester.tap(find.byTooltip('설정'));
      await tester.pumpAndSettle();
      expect(find.text('SETTINGS'), findsOneWidget);
    });

    testWidgets('설정에서 프로필을 바꾸고 돌아오면 새 사진이 보인다', (tester) async {
      const url = 'https://example.com/new.png';
      final service = _FakeMyPageService(_data());
      await openMyPage(tester, service);

      await tester.tap(find.byTooltip('설정'));
      await tester.pumpAndSettle();
      service.data = _data(profileImageUrl: url);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('마이페이지'), findsOneWidget);
      expect(service.loadCount, 2);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.image is NetworkImage &&
              (w.image as NetworkImage).url == url,
        ),
        findsOneWidget,
      );
    });

    testWidgets('설정에서 돌아와 새로 고치지 못해도 마이페이지는 그대로 보인다', (tester) async {
      final service = _FakeMyPageService(_data());
      await openMyPage(tester, service);

      await tester.tap(find.byTooltip('설정'));
      await tester.pumpAndSettle();
      service.error = const MyPageException();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('토글이'), findsOneWidget);
    });

    testWidgets('설정에서 들어오면 설정 버튼이 없다', (tester) async {
      await openMyPage(
        tester,
        _FakeMyPageService(_data()),
        location: AppRoutes.mypageFromSettings,
      );

      expect(find.text('토글이'), findsOneWidget);
      expect(find.byTooltip('설정'), findsNothing);
    });
  });

  group('해시태그 전체보기', () {
    Future<void> openCloud(
      WidgetTester tester, {
      List<TagCount>? tags,
      MyPageService? service,
    }) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: HashtagCloudScreen(tags: tags, service: service),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('태그가 화면보다 넓으면 더 보기 화살표가 나오고, 끝까지 가면 사라진다', (tester) async {
      await openCloud(
        tester,
        tags: [for (var i = 0; i < 60; i++) TagCount('긴해시태그$i', 60 - i)],
      );

      expect(find.byTooltip('해시태그 더 보기'), findsOneWidget);

      // 화살표를 눌러 끝까지 이동
      for (var i = 0; i < 20; i++) {
        if (find.byTooltip('해시태그 더 보기').evaluate().isEmpty) break;
        await tester.tap(find.byTooltip('해시태그 더 보기'));
        await tester.pumpAndSettle();
      }

      expect(find.byTooltip('해시태그 더 보기'), findsNothing);
    });

    testWidgets('태그가 적으면 화살표가 없다', (tester) async {
      await openCloud(
        tester,
        tags: const [TagCount('커피', 3), TagCount('데님', 1)],
      );

      expect(find.text('#커피'), findsOneWidget);
      expect(find.byTooltip('해시태그 더 보기'), findsNothing);
    });

    testWidgets('많이 쓴 태그가 더 크게 보인다', (tester) async {
      await openCloud(
        tester,
        tags: const [TagCount('커피', 9), TagCount('재즈', 1)],
      );

      final big = tester.widget<Text>(find.text('#커피')).style!.fontSize!;
      final small = tester.widget<Text>(find.text('#재즈')).style!.fontSize!;
      expect(big, greaterThan(small));
    });

    testWidgets('태그를 넘겨받지 못하면 직접 불러온다', (tester) async {
      final service = _FakeMyPageService(_data(tagCount: 3));
      await openCloud(tester, service: service);

      expect(service.loadCount, 1);
      expect(find.text('총 3개'), findsOneWidget);
    });

    testWidgets('비회원이 주소로 바로 들어오면 로그인 안내를 보여준다', (tester) async {
      final service = _FakeMyPageService(_data())
        ..error = const MyPageLoginRequiredException();
      final router = GoRouter(
        initialLocation: AppRoutes.mypageHashtags,
        routes: [
          GoRoute(
            path: AppRoutes.mypageHashtags,
            builder: (context, state) => HashtagCloudScreen(service: service),
          ),
          GoRoute(
            path: AppRoutes.login,
            builder: (context, state) => const Scaffold(body: Text('LOGIN')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();

      expect(find.text('로그인하면 해시태그를 볼 수 있어요.'), findsOneWidget);
      expect(find.text('다시 시도'), findsNothing);

      await tester.tap(find.text('로그인하기'));
      await tester.pumpAndSettle();

      expect(find.text('LOGIN'), findsOneWidget);
    });

    testWidgets('불러오기에 실패하면 다시 시도할 수 있다', (tester) async {
      final service = _FakeMyPageService(_data(tagCount: 3))
        ..error = const MyPageException();
      await openCloud(tester, service: service);

      expect(find.text('정보를 불러오지 못했어요.'), findsOneWidget);

      service.error = null;
      await tester.tap(find.text('다시 시도'));
      await tester.pumpAndSettle();

      expect(find.text('총 3개'), findsOneWidget);
    });

    testWidgets('태그가 없으면 안내 문구를 보여준다', (tester) async {
      await openCloud(tester, tags: const []);

      expect(find.text('아직 기록한 해시태그가 없어요.'), findsOneWidget);
    });
  });
}
