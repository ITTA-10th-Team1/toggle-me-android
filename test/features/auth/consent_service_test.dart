import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toggle_me/core/network/member_api.dart';
import 'package:toggle_me/features/auth/data/consent_service.dart';
import 'package:toggle_me/features/auth/data/consent_store.dart';
import 'package:toggle_me/features/auth/data/token_storage.dart';

void main() {
  const store = ConsentStore();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('동의 상태 읽기', () {
    test('빠진 필수 동의와 AI 사진 분석 동의를 읽어요', () async {
      final adapter = _Adapter(
        (_) => (
          200,
          {
            'nickname': '토글이',
            'missingConsents': ['TERMS', 'AGE_18'],
            'aiPhotoConsented': true,
          },
        ),
      );
      final status = await _service(adapter).load();

      expect(adapter.requests.single.path, '/api/v1/members/me');
      expect(status!.missing, ['TERMS', 'AGE_18']);
      expect(status.hasMissing, isTrue);
      expect(status.aiPhotoConsented, isTrue);
    });

    test('필수 동의를 다 했으면 빈 목록이에요', () async {
      final adapter = _Adapter(
        (_) => (200, {'missingConsents': [], 'aiPhotoConsented': false}),
      );
      final status = await _service(adapter).load();

      expect(status!.hasMissing, isFalse);
      expect(status.aiPhotoConsented, isFalse);
    });

    test('동의 기능이 배포되기 전 서버면 null이에요', () async {
      final adapter = _Adapter((_) => (200, {'nickname': '토글이'}));

      expect(await _service(adapter).load(), isNull);
    });
  });

  group('약관 동의 저장', () {
    test('필수 3개를 POST /members/me/consents로 보내고 기기에도 표시해요', () async {
      final adapter = _Adapter((_) => (204, null));
      await _service(adapter).agree(aiPhoto: false);

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/api/v1/members/me/consents');
      expect(request.data, {
        'types': ['TERMS', 'PRIVACY', 'AGE_18'],
      });
      expect(request.headers['Authorization'], 'Bearer access');
      expect(await store.isAgreed(), isTrue);
    });

    test('AI 사진 분석도 고르면 같이 보내요', () async {
      final adapter = _Adapter((_) => (204, null));
      await _service(adapter).agree(aiPhoto: true);

      expect(adapter.requests.single.data, {
        'types': ['TERMS', 'PRIVACY', 'AGE_18', 'AI_PHOTO'],
      });
    });

    test('서버가 거절하면 서버 문장으로 알려주고 기기에 표시하지 않아요', () async {
      final adapter = _Adapter(
        (_) => (400, {'code': 'INVALID_INPUT_VALUE', 'message': '잘못된 요청이에요.'}),
      );

      await expectLater(
        _service(adapter).agree(aiPhoto: false),
        throwsA(
          isA<MemberApiException>().having(
            (e) => e.message,
            'message',
            '잘못된 요청이에요.',
          ),
        ),
      );
      expect(await store.isAgreed(), isFalse);
    });

    test('동의 기능이 없는 서버(404)면 기기 표시만 남기고 넘어가요', () async {
      final adapter = _Adapter(
        (_) => (
          404,
          {'code': 'RESOURCE_NOT_FOUND', 'message': '요청한 경로를 찾을 수 없습니다.'},
        ),
      );
      await _service(adapter).agree(aiPhoto: false);

      expect(await store.isAgreed(), isTrue);
    });
  });

  group('AI 사진 분석 동의 (설정)', () {
    test('켜면 AI_PHOTO만 POST해요', () async {
      final adapter = _Adapter((_) => (204, null));
      await _service(adapter).setAiPhoto(true);

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/api/v1/members/me/consents');
      expect(request.data, {
        'types': ['AI_PHOTO'],
      });
    });

    test('끄면 DELETE /members/me/consents/AI_PHOTO', () async {
      final adapter = _Adapter((_) => (204, null));
      await _service(adapter).setAiPhoto(false);

      final request = adapter.requests.single;
      expect(request.method, 'DELETE');
      expect(request.path, '/api/v1/members/me/consents/AI_PHOTO');
    });
  });

  group('회원 설정 경로 확인', () {
    test('빠진 필수 동의가 있으면 약관 화면으로 보내요', () async {
      final adapter = _Adapter(
        (_) => (
          200,
          {
            'missingConsents': ['PRIVACY'],
          },
        ),
      );

      expect(await _service(adapter).redirectUnlessAgreed('/terms'), '/terms');
    });

    test('다 했으면 그대로 들어가요 (기기 표시가 없어도)', () async {
      final adapter = _Adapter((_) => (200, {'missingConsents': []}));

      expect(await _service(adapter).redirectUnlessAgreed('/terms'), isNull);
    });

    test('동의 기능이 없는 서버면 예전처럼 기기 표시로 확인해요', () async {
      final adapter = _Adapter((_) => (200, {'nickname': '토글이'}));
      final service = _service(adapter);

      expect(await service.redirectUnlessAgreed('/terms'), '/terms');
      await store.markAgreed();
      expect(await service.redirectUnlessAgreed('/terms'), isNull);
    });
  });
}

ConsentService _service(_Adapter adapter) => ConsentService(
  api: MemberApi(
    tokens: _Tokens(),
    dio: Dio(BaseOptions(baseUrl: 'https://example.test'))
      ..httpClientAdapter = adapter,
  ),
);

class _Tokens extends TokenStorage {
  @override
  Future<String?> getAccessToken() async => 'access';

  @override
  Future<String?> getRefreshToken() async => 'refresh';
}

class _Adapter implements HttpClientAdapter {
  _Adapter(this.reply);

  /// (상태 코드, 응답 본문). 본문이 null이면 빈 응답이에요. (204)
  final (int, Object?) Function(RequestOptions) reply;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    requests.add(o);
    final (status, body) = reply(o);
    return ResponseBody.fromString(
      body == null ? '' : jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
