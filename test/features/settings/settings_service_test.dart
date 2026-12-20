import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toggle_me/core/network/member_api.dart';
import 'package:toggle_me/features/auth/data/google_auth_client.dart';
import 'package:toggle_me/features/auth/data/kakao_auth_client.dart';
import 'package:toggle_me/features/auth/data/models/login_method.dart';
import 'package:toggle_me/features/auth/data/token_storage.dart';
import 'package:toggle_me/features/room/data/weather_region_store.dart';
import 'package:toggle_me/features/settings/data/models/settings_account.dart';
import 'package:toggle_me/features/settings/data/settings_service.dart';

/// 기기 저장소 대신 메모리에 저장하는 가짜
class _Tokens extends TokenStorage {
  _Tokens({this.access, this.refresh, this.method});

  String? access;
  String? refresh;
  LoginMethod? method;

  @override
  Future<String?> getAccessToken() async => access;
  @override
  Future<String?> getRefreshToken() async => refresh;
  @override
  Future<LoginMethod?> getLoginMethod() async => method;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    access = accessToken;
    refresh = refreshToken;
  }

  @override
  Future<void> clearTokens() async {
    access = null;
    refresh = null;
    method = null;
  }
}

/// 서버 대신 정해진 응답을 돌려주고, 받은 요청을 기록해요.
class _Adapter implements HttpClientAdapter {
  _Adapter(this.handle);

  final (int, Object?) Function(RequestOptions) handle;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    requests.add(options);
    final (status, body) = handle(options);
    return ResponseBody.fromString(
      status == 204 ? '' : jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _FakeKakao extends KakaoAuthClient {
  _FakeKakao(this.token);
  final String? token;
  @override
  Future<String?> login() async => token;
}

class _FakeGoogle extends GoogleAuthClient {
  _FakeGoogle(this.token);
  final String? token;
  @override
  Future<String?> login() async => token;
}

MemberApi _api(_Adapter adapter, _Tokens tokens) => MemberApi(
  dio: Dio(BaseOptions(baseUrl: 'https://example.test'))
    ..httpClientAdapter = adapter,
  tokens: tokens,
);

void main() {
  late _Tokens tokens;
  late _Tokens guestTokens;
  late _Adapter adapter;
  late _Adapter guestAdapter;

  ApiSettingsService service({String? kakao, String? google}) =>
      ApiSettingsService(
        api: _api(adapter, tokens),
        guestApi: _api(guestAdapter, guestTokens),
        kakaoAuthClient: _FakeKakao(kakao),
        googleAuthClient: _FakeGoogle(google),
        readAppVersion: () async => '1.0.0',
      );

  setUp(() {
    tokens = _Tokens(
      access: 'access',
      refresh: 'refresh',
      method: LoginMethod.local,
    );
    guestTokens = _Tokens();
    adapter = _Adapter((_) => (204, null));
    guestAdapter = _Adapter((_) => (204, null));
  });

  group('AI 사진 분석 동의', () {
    test('끄면 DELETE /members/me/consents/AI_PHOTO, 켜면 POST', () async {
      await service().setAiPhotoConsent(false);
      expect(adapter.requests.last.method, 'DELETE');
      expect(
        adapter.requests.last.path,
        '/api/v1/members/me/consents/AI_PHOTO',
      );

      await service().setAiPhotoConsent(true);
      expect(adapter.requests.last.method, 'POST');
      expect(adapter.requests.last.path, '/api/v1/members/me/consents');
      expect(adapter.requests.last.data, {
        'types': ['AI_PHOTO'],
      });
    });

    test('서버가 거절하면 서버 문장으로 알려준다', () async {
      adapter = _Adapter(
        (_) => (400, {'code': 'X', 'message': '잠시 후 다시 시도해 주세요.'}),
      );
      await expectLater(
        service().setAiPhotoConsent(true),
        throwsA(
          isA<SettingsException>().having(
            (e) => e.message,
            'message',
            '잠시 후 다시 시도해 주세요.',
          ),
        ),
      );
    });
  });

  group('불러오기', () {
    test('회원이면 닉네임과 저장된 로그인 방식을 돌려준다', () async {
      adapter = _Adapter((_) => (200, {'nickname': '토글이', 'guest': false}));

      final account = await service().load();

      expect(adapter.requests.single.path, '/api/v1/members/me');
      expect(account.nickname, '토글이');
      expect(account.loginMethod, LoginMethod.local);
      expect(account.isGuest, isFalse);
    });

    test('프로필 사진 주소도 같이 읽는다 (없으면 null)', () async {
      adapter = _Adapter(
        (_) => (
          200,
          {'nickname': '토글이', 'profileImageUrl': 'https://cdn.test/p.jpg'},
        ),
      );
      expect(
        (await service().load()).profileImageUrl,
        'https://cdn.test/p.jpg',
      );

      adapter = _Adapter((_) => (200, {'nickname': '토글이'}));
      expect((await service().load()).profileImageUrl, isNull);
    });

    test('AI 사진 분석 동의 상태도 읽는다 (동의 기능 없는 서버면 null)', () async {
      adapter = _Adapter(
        (_) => (
          200,
          {'nickname': '토글이', 'missingConsents': [], 'aiPhotoConsented': true},
        ),
      );
      expect((await service().load()).aiPhotoConsented, isTrue);

      adapter = _Adapter((_) => (200, {'nickname': '토글이'}));
      expect((await service().load()).aiPhotoConsented, isNull);
    });

    test('회원 번호도 같이 읽는다 (날씨 지역 저장용)', () async {
      adapter = _Adapter((_) => (200, {'memberId': 7, 'nickname': '토글이'}));

      final account = await service().load();

      expect(account.memberId, 7);
    });

    test('회원 토큰이 없고 비회원 토큰이 있으면 비회원이다', () async {
      tokens = _Tokens();
      guestTokens = _Tokens(access: 'g', refresh: 'gr');

      final account = await service().load();

      expect(account.isGuest, isTrue);
      expect(account.canLogout, isFalse);
    });

    test('로그인 유지 기간이 지나 갱신이 거절되면 로그인이 필요하다', () async {
      adapter = _Adapter(
        (options) => options.path == '/api/v1/auth/token/refresh'
            ? (401, {'code': 'INVALID_REFRESH_TOKEN', 'message': '만료'})
            : (401, {'code': 'UNAUTHORIZED', 'message': '인증 필요'}),
      );

      await expectLater(
        service().load(),
        throwsA(isA<SettingsLoginRequiredException>()),
      );
      expect(tokens.refresh, isNull);
    });

    test('서버 오류면 토큰은 그대로 두고 다시 시도할 수 있게 알린다', () async {
      adapter = _Adapter(
        (_) => (500, {'code': 'SERVER', 'message': '잠시 후 다시'}),
      );

      await expectLater(
        service().load(),
        throwsA(
          isA<SettingsException>().having(
            (e) => e.message,
            'message',
            '잠시 후 다시',
          ),
        ),
      );
      expect(tokens.refresh, 'refresh');
    });

    test('아무 토큰도 없으면 로그인이 필요하다', () async {
      tokens = _Tokens();

      expect(service().load(), throwsA(isA<SettingsLoginRequiredException>()));
    });
  });

  group('비밀번호 변경', () {
    test('명세대로 보내고, 응답의 새 토큰을 저장한다', () async {
      adapter = _Adapter(
        (_) => (200, {'accessToken': 'new-a', 'refreshToken': 'new-r'}),
      );

      await service().changePassword(
        currentPassword: 'old1234!',
        newPassword: 'new1234!',
      );

      final request = adapter.requests.single;
      expect(request.method, 'PUT');
      expect(request.path, '/api/v1/auth/password');
      expect(request.data, {
        'currentPassword': 'old1234!',
        'newPassword': 'new1234!',
      });
      expect(tokens.access, 'new-a');
      expect(tokens.refresh, 'new-r');
    });

    test('현재 비밀번호가 틀리면 그 칸의 오류로 알려준다', () async {
      adapter = _Adapter(
        (_) => (
          400,
          {
            'code': 'CURRENT_PASSWORD_MISMATCH',
            'message': '현재 비밀번호가 올바르지 않습니다.',
          },
        ),
      );

      await expectLater(
        service().changePassword(currentPassword: 'x', newPassword: 'y'),
        throwsA(
          isA<PasswordChangeException>()
              .having((e) => e.isCurrentPasswordWrong, '현재 비밀번호 틀림', isTrue)
              .having((e) => e.message, 'message', '현재 비밀번호가 올바르지 않습니다.'),
        ),
      );
      expect(tokens.access, 'access');
    });
  });

  group('회원 탈퇴', () {
    const local = SettingsAccount.member(
      nickname: '토글이',
      loginMethod: LoginMethod.local,
    );

    test('자체 계정은 비밀번호를 보내고, 성공하면 토큰을 지운다', () async {
      final done = await service().withdraw(local, password: 'abcd123!');

      final request = adapter.requests.single;
      expect(done, isTrue);
      expect(request.method, 'DELETE');
      expect(request.path, '/api/v1/members/me');
      expect(request.data, {'password': 'abcd123!'});
      expect(tokens.access, isNull);
      expect(tokens.method, isNull);
    });

    test('카카오는 다시 로그인해서 받은 카카오 토큰을 보낸다', () async {
      final done = await service(kakao: 'kakao-token').withdraw(
        const SettingsAccount.member(
          nickname: '토글이',
          loginMethod: LoginMethod.kakao,
        ),
      );

      expect(done, isTrue);
      expect(adapter.requests.single.data, {'kakaoAccessToken': 'kakao-token'});
    });

    test('구글은 다시 로그인해서 받은 ID 토큰을 보낸다', () async {
      await service(google: 'google-token').withdraw(
        const SettingsAccount.member(
          nickname: '토글이',
          loginMethod: LoginMethod.google,
        ),
      );

      expect(adapter.requests.single.data, {'googleIdToken': 'google-token'});
    });

    test('다시 로그인을 취소하면 요청하지 않고 false를 돌려준다', () async {
      final done = await service().withdraw(
        const SettingsAccount.member(
          nickname: '토글이',
          loginMethod: LoginMethod.kakao,
        ),
      );

      expect(done, isFalse);
      expect(adapter.requests, isEmpty);
      expect(tokens.access, 'access');
    });

    test('비회원은 비회원 토큰으로 탈퇴하고 비회원 토큰을 지운다', () async {
      guestTokens = _Tokens(access: 'g', refresh: 'gr');

      await service().withdraw(const SettingsAccount.guest());

      expect(adapter.requests, isEmpty);
      expect(guestAdapter.requests.single.method, 'DELETE');
      expect(guestAdapter.requests.single.headers['Authorization'], 'Bearer g');
      expect(guestTokens.access, isNull);
      expect(tokens.access, 'access');
    });

    test('본인 확인에 실패하면 서버 문구를 전달하고 토큰은 남긴다', () async {
      adapter = _Adapter(
        (_) => (
          400,
          {'code': 'WITHDRAWAL_REAUTH_FAILED', 'message': '본인 확인에 실패했습니다.'},
        ),
      );

      await expectLater(
        service().withdraw(local, password: 'wrong'),
        throwsA(
          isA<SettingsException>().having(
            (e) => e.message,
            'message',
            '본인 확인에 실패했습니다.',
          ),
        ),
      );
      expect(tokens.access, 'access');
    });

    test('로그인 방식을 모르면 요청하지 않고 다시 로그인하라고 안내한다', () async {
      await expectLater(
        service().withdraw(const SettingsAccount.member(nickname: '토글이')),
        throwsA(isA<SettingsException>()),
      );
      expect(adapter.requests, isEmpty);
    });
  });

  group('날씨 지역', () {
    const seoul = (
      province: '서울특별시',
      district: '종로구',
      lat: 37.5704,
      lon: 126.9816,
    );
    const store = WeatherRegionStore();

    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('회원은 내 회원 번호 자리에 저장하고 읽는다', () async {
      const me = SettingsAccount.member(nickname: '토글이', memberId: 7);

      await service().saveWeatherRegion(me, seoul);

      expect(await service().readWeatherRegion(me), seoul);
      // 방 화면이 읽는 자리와 같아요.
      expect(await store.read(memberId: 7), seoul);
      expect(await store.read(memberId: null), isNull);
    });

    test('null을 저장하면 지워져서 날씨가 꺼진다', () async {
      const me = SettingsAccount.member(nickname: '토글이', memberId: 7);
      await store.save(seoul, memberId: 7);

      await service().saveWeatherRegion(me, null);

      expect(await store.read(memberId: 7), isNull);
    });

    test('비회원은 비회원 자리에 저장한다', () async {
      await service().saveWeatherRegion(const SettingsAccount.guest(), seoul);

      expect(await store.read(memberId: null), seoul);
    });

    test('회원 번호를 모르면 비회원 자리에 저장하지 않고 오류를 낸다', () async {
      const me = SettingsAccount.member(nickname: '토글이');

      await expectLater(
        service().saveWeatherRegion(me, seoul),
        throwsA(isA<SettingsException>()),
      );
      expect(await store.read(memberId: null), isNull);
    });
  });
}
