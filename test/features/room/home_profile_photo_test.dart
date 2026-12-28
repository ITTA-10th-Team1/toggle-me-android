import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toggle_me/app/router/app_routes.dart';
import 'package:toggle_me/core/network/member_api.dart';
import 'package:toggle_me/features/auth/data/token_storage.dart';
import 'package:toggle_me/features/room/data/room_repository.dart';
import 'package:toggle_me/features/room/presentation/member_room_screen.dart';

/// 홈 화면 왼쪽 위 마이페이지 아이콘에 내 프로필 사진이 보이는지 확인해요. (이슈 #35)

/// 기기 저장소 대신 메모리에 있는 로그인 토큰
class _MemoryTokens extends TokenStorage {
  @override
  Future<String?> getAccessToken() async => 'access';
  @override
  Future<String?> getRefreshToken() async => 'refresh';
}

/// 방이 있는 회원을 돌려주는 가짜 서버. [photoUrl]로 프로필 사진을 바꿔요.
class _FakeServer implements HttpClientAdapter {
  String? photoUrl;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final body = switch (options.path) {
      '/api/v1/members/me' => {
        'memberId': 7,
        'nickname': '토글이',
        'onboardingStep': 'DONE',
        'profileImageUrl': photoUrl,
      },
      '/api/v1/rooms' => [
        {'id': 83, 'visibility': 'SOCIAL_ON'},
      ],
      '/api/v1/rooms/83/floors' => [
        {'id': 51, 'floorNumber': 1},
      ],
      _ => <Object>[],
    };
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// 테스트에는 웹뷰가 없어서, 3D 방은 '불러오는 중'에 멈춰 둬요.
/// (3D 뷰어가 처음에 여는 내부 서버를 열리지 않게 해요)
final class _No3dViewer extends IOOverrides {
  @override
  Future<ServerSocket> serverSocketBind(
    dynamic address,
    int port, {
    int backlog = 0,
    bool v6Only = false,
    bool shared = false,
  }) => Completer<ServerSocket>().future;
}

const _oldPhoto = 'https://example.com/old.png';
const _newPhoto = 'https://example.com/new.png';

void main() {
  late _FakeServer server;
  late GoRouter router;

  setUp(() {
    IOOverrides.global = _No3dViewer();
    // 이용 가이드를 이미 본 회원이라 홈 화면만 떠요.
    FlutterSecureStorage.setMockInitialValues({'usageGuide.v1.7': 'completed'});
    SharedPreferences.setMockInitialValues({});
    server = _FakeServer();
  });

  tearDown(() => IOOverrides.global = null);

  Future<void> settle(WidgetTester tester) async {
    // 홈 화면은 계속 움직이는 그림이 있어서 pumpAndSettle 대신 조금씩 넘겨요.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> openHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
      ..httpClientAdapter = server;
    router = GoRouter(
      initialLocation: AppRoutes.room,
      routes: [
        GoRoute(
          path: AppRoutes.room,
          builder: (_, _) => MemberRoomScreen(
            repository: RoomRepository(
              MemberApi(dio: dio, tokens: _MemoryTokens()),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.mypage,
          builder: (_, _) => const Scaffold(body: Text('마이페이지 화면')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await settle(tester);
  }

  final icon = find.byTooltip('마이페이지');

  Finder photo(String url) => find.descendant(
    of: icon,
    matching: find.byWidgetPredicate(
      (w) =>
          w is Image &&
          w.image is NetworkImage &&
          (w.image as NetworkImage).url == url,
    ),
  );

  final anyImage = find.descendant(of: icon, matching: find.byType(Image));
  final basicImage = find.descendant(
    of: icon,
    matching: find.byIcon(Icons.person),
  );

  testWidgets('프로필 사진이 있으면 홈 아이콘에 그 사진이 보인다', (tester) async {
    server.photoUrl = _oldPhoto;
    await openHome(tester);

    expect(photo(_oldPhoto), findsOneWidget);
  });

  testWidgets('프로필 사진이 없으면 예시 사진이 아닌 기본 이미지가 보인다', (tester) async {
    await openHome(tester);

    expect(icon, findsOneWidget);
    expect(anyImage, findsNothing);
    expect(basicImage, findsOneWidget);
  });

  testWidgets('마이페이지에서 사진을 바꾸고 돌아오면 새 사진이 보인다', (tester) async {
    server.photoUrl = _oldPhoto;
    await openHome(tester);

    await tester.tap(icon);
    await settle(tester);
    expect(find.text('마이페이지 화면'), findsOneWidget);
    server.photoUrl = _newPhoto;
    router.pop();
    await settle(tester);

    expect(photo(_newPhoto), findsOneWidget);
    expect(photo(_oldPhoto), findsNothing);
  });

  testWidgets('마이페이지에서 사진을 지우고 돌아오면 기본 이미지가 보인다', (tester) async {
    server.photoUrl = _oldPhoto;
    await openHome(tester);

    await tester.tap(icon);
    await settle(tester);
    server.photoUrl = null;
    router.pop();
    await settle(tester);

    expect(anyImage, findsNothing);
    expect(basicImage, findsOneWidget);
  });
}
