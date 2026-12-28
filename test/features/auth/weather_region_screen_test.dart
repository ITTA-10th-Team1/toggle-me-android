import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toggle_me/app/router/app_routes.dart';
import 'package:toggle_me/features/auth/presentation/weather_region_screen.dart';
import 'package:toggle_me/features/room/data/weather_region_store.dart';
import 'package:toggle_me/features/settings/data/weather_region_models.dart';
import 'package:toggle_me/features/settings/data/weather_regions.dart';

void main() {
  const store = WeatherRegionStore();
  const seoulJongno = (
    province: '서울특별시',
    district: '종로구',
    lat: 37.5704,
    lon: 126.9816,
  );

  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// 지역 선택 화면만 있는 작은 앱. 다음 화면은 이름만 보여줘요.
  Future<void> openRegion(
    WidgetTester tester,
    WeatherRegionPurpose purpose, {
    Future<int> Function()? readMemberId,
  }) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Widget page(String text) => Scaffold(body: Text(text));
    final router = GoRouter(
      initialLocation: AppRoutes.weatherRegion,
      routes: [
        GoRoute(
          path: AppRoutes.weatherRegion,
          builder: (_, _) => WeatherRegionScreen(
            purpose: purpose,
            readMemberId: readMemberId ?? () async => 7,
          ),
        ),
        GoRoute(
          path: AppRoutes.memberSetup,
          builder: (_, _) => page('MEMBER_SETUP'),
        ),
        GoRoute(
          path: AppRoutes.room,
          builder: (_, state) => page('ROOM ${state.uri.query}'),
        ),
        GoRoute(
          path: AppRoutes.guestIntro,
          builder: (_, _) => page('GUEST_INTRO'),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
  }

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

  bool startEnabled(WidgetTester tester) =>
      tester
          .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, '시작하기'))
          .onPressed !=
      null;

  testWidgets('처음에는 시·군·구가 잠겨 있고 시작하기가 꺼져 있다', (tester) async {
    await openRegion(tester, WeatherRegionPurpose.signup);

    expect(find.text('어느 지역 날씨를\n방에 보여줄까요?'), findsOneWidget);
    expect(find.text('가입 마지막 단계예요.'), findsOneWidget);
    expect(find.text('시·도를 먼저 골라주세요'), findsOneWidget);
    expect(startEnabled(tester), isFalse);

    // 잠긴 시·군·구를 눌러도 목록이 열리지 않아요.
    await tester.tap(find.text('시·도를 먼저 골라주세요'));
    await tester.pumpAndSettle();
    expect(find.text('종로구'), findsNothing);
  });

  testWidgets('시·도와 시·군·구를 모두 고르면 시작하기가 켜진다', (tester) async {
    await openRegion(tester, WeatherRegionPurpose.signup);

    await pick(tester, '시·도 선택', '서울특별시');
    expect(startEnabled(tester), isFalse);
    await pick(tester, '시·군·구 선택', '종로구');

    expect(startEnabled(tester), isTrue);
  });

  testWidgets('시·도와 시·군·구가 가나다순으로 나온다', (tester) async {
    /// 드롭다운에 들어 있는 지역 이름을 위에서부터
    List<String> names<T>(String Function(T) nameOf) => [
      for (final item
          in tester
              .widget<DropdownButton<T>>(find.byType(DropdownButton<T>))
              .items!)
        nameOf(item.value as T),
    ];

    await openRegion(tester, WeatherRegionPurpose.signup);
    final provinces = names<WeatherProvince>((p) => p.name);
    expect(provinces, hasLength(16));
    expect(provinces.take(3), ['강원특별자치도', '경기도', '경상남도']);
    expect(provinces, [...provinces]..sort());

    await pick(tester, '시·도 선택', '서울특별시');
    final districts = names<WeatherDistrict>((d) => d.name);
    expect(districts, hasLength(25));
    expect(districts.take(3), ['강남구', '강동구', '강북구']);
    expect(districts, [...districts]..sort());
  });

  testWidgets('시·도를 바꾸면 시·군·구를 다시 골라야 한다', (tester) async {
    await openRegion(tester, WeatherRegionPurpose.signup);
    await pick(tester, '시·도 선택', '서울특별시');
    await pick(tester, '시·군·구 선택', '종로구');

    await pick(tester, '서울특별시', '부산광역시');

    expect(find.text('종로구'), findsNothing);
    expect(find.text('시·군·구 선택'), findsOneWidget);
    expect(startEnabled(tester), isFalse);
  });

  group('가입 마지막 단계', () {
    testWidgets('시작하면 내 회원 번호 자리에 저장하고 회원 설정으로 간다', (tester) async {
      await openRegion(tester, WeatherRegionPurpose.signup);
      await pick(tester, '시·도 선택', '서울특별시');
      await pick(tester, '시·군·구 선택', '종로구');

      await tester.tap(find.text('시작하기'));
      await tester.pumpAndSettle();

      expect(find.text('MEMBER_SETUP'), findsOneWidget);
      expect(await store.read(memberId: 7), seoulJongno);
    });

    testWidgets('건너뛰면 저장하지 않고 회원 설정으로 간다', (tester) async {
      await openRegion(tester, WeatherRegionPurpose.signup);

      await tester.tap(find.text('건너뛰기'));
      await tester.pumpAndSettle();

      expect(find.text('MEMBER_SETUP'), findsOneWidget);
      expect(await store.read(memberId: 7), isNull);
    });

    testWidgets('건너뛰면 전에 골라둔 지역도 지운다 (날씨 꺼짐)', (tester) async {
      await store.save(seoulJongno, memberId: 7);
      await openRegion(tester, WeatherRegionPurpose.signup);

      await tester.tap(find.text('건너뛰기'));
      await tester.pumpAndSettle();

      expect(find.text('MEMBER_SETUP'), findsOneWidget);
      expect(await store.read(memberId: 7), isNull);
    });

    testWidgets('회원 정보를 못 읽어도 건너뛰기는 다음 화면으로 간다', (tester) async {
      await openRegion(
        tester,
        WeatherRegionPurpose.signup,
        readMemberId: () async => throw Exception('network'),
      );

      await tester.tap(find.text('건너뛰기'));
      await tester.pumpAndSettle();

      expect(find.text('MEMBER_SETUP'), findsOneWidget);
    });

    testWidgets('회원 정보를 못 읽으면 안내하고 그대로 있다', (tester) async {
      await openRegion(
        tester,
        WeatherRegionPurpose.signup,
        readMemberId: () async => throw Exception('network'),
      );
      await pick(tester, '시·도 선택', '서울특별시');
      await pick(tester, '시·군·구 선택', '종로구');

      await tester.tap(find.text('시작하기'));
      await tester.pumpAndSettle();

      expect(find.text('지역을 저장하지 못했어요. 잠시 후 다시 시도해 주세요.'), findsOneWidget);
      expect(find.text('MEMBER_SETUP'), findsNothing);
      expect(startEnabled(tester), isTrue);
    });
  });

  group('비회원 시작', () {
    testWidgets('시작하면 비회원 자리에 저장하고 비회원 방으로 간다', (tester) async {
      await openRegion(tester, WeatherRegionPurpose.guest);
      expect(find.text('비회원도 날씨를 볼 수 있어요.'), findsOneWidget);
      // 비회원은 건너뛰면 설정을 열 수 없어서, 로그인 후에 고를 수 있다고 안내해요.
      expect(
        find.text('건너뛰면 날씨 효과 없이 시작해요.\n로그인하면 설정 > 날씨 맞춤 배경에서 고를 수 있어요.'),
        findsOneWidget,
      );
      await pick(tester, '시·도 선택', '서울특별시');
      await pick(tester, '시·군·구 선택', '종로구');

      await tester.tap(find.text('시작하기'));
      await tester.pumpAndSettle();

      expect(find.text('ROOM guest=1'), findsOneWidget);
      expect(await store.read(memberId: null), seoulJongno);
    });

    testWidgets('건너뛰면 비회원 자리에 남은 지역을 지우고 비회원 방으로 간다', (tester) async {
      await store.save(seoulJongno, memberId: null);
      await openRegion(tester, WeatherRegionPurpose.guest);

      await tester.tap(find.text('건너뛰기'));
      await tester.pumpAndSettle();

      expect(find.text('ROOM guest=1'), findsOneWidget);
      expect(await store.read(memberId: null), isNull);
    });

    testWidgets('휴대폰 뒤로가기는 비회원 안내 화면으로 간다', (tester) async {
      await openRegion(tester, WeatherRegionPurpose.guest);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('GUEST_INTRO'), findsOneWidget);
    });
  });

  group('지역 목록 (기상청 자료)', () {
    test('시·도 16개, 시·군·구 256개', () {
      expect(weatherProvinces, hasLength(16));
      final count = weatherProvinces.fold<int>(
        0,
        (sum, p) => sum + p.districts.length,
      );
      expect(count, 256);
    });

    test('모든 지역이 날씨 서버가 받는 좌표 범위 안이고 저장할 수 있다', () {
      for (final province in weatherProvinces) {
        for (final district in province.districts) {
          expect(
            isValidWeatherRegion(district.toRegion(province)),
            isTrue,
            reason: '${province.name} ${district.name}',
          );
        }
      }
    });

    test('같은 시·도 안에 이름이 겹치는 시·군·구가 없다', () {
      for (final province in weatherProvinces) {
        final names = province.districts.map((d) => d.name).toList();
        expect(names.toSet(), hasLength(names.length), reason: province.name);
      }
    });
  });
}
