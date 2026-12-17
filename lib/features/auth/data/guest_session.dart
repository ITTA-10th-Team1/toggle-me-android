import 'package:dio/dio.dart';

import '../../../core/network/member_api.dart';
import 'token_storage.dart';

final guestSession = GuestSession();

/// Keeps the guest account across visits and app restarts. MemberApi handles
/// the authenticated request and single-use refresh token rotation.
class GuestSession {
  GuestSession({Dio? dio, TokenStorage? tokens, DateTime Function()? now})
    : _api = MemberApi(dio: dio, tokens: tokens ?? TokenStorage.guest()),
      _now = now ?? DateTime.now;

  final MemberApi _api;
  final DateTime Function() _now;
  Future<void>? _creating;
  DateTime? _retryAt;

  Future<Object?> request(
    String path, {
    required bool Function() isActive,
  }) async {
    Future<Object?> fetch() async {
      final session = await _api.captureSession(isActive: isActive);
      return session.request('GET', path);
    }

    await _ensureAccount();
    try {
      return await fetch();
    } on MemberApiException {
      // A rejected refresh clears both guest tokens. Network and server
      // failures leave them intact, so another account is never created then.
      if (!isActive() || await _api.hasSession) rethrow;
      await _ensureAccount();
      return fetch();
    }
  }

  Future<void> _ensureAccount() async {
    final hasSession = await _api.hasSession;
    final pending = _creating;
    if (pending != null) return pending;
    if (hasSession) return;

    final retryAt = _retryAt;
    if (retryAt != null && _now().isBefore(retryAt)) {
      throw const MemberApiException(
        'GUEST_SIGNUP_TOO_MANY_REQUESTS',
        'Guest account creation is temporarily limited.',
      );
    }
    final create = _create();
    _creating = create;
    try {
      await create;
    } finally {
      _creating = null;
    }
  }

  Future<void> _create() async {
    if (_api.dio.options.baseUrl.isEmpty) {
      throw const MemberApiException('CONFIGURATION', 'API URL is missing.');
    }
    try {
      final response = await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/auth/guest',
      );
      if (response.data
          case {
            'accessToken': final String access,
            'refreshToken': final String refresh,
            'guest': true,
          }
          when access.isNotEmpty && refresh.isNotEmpty) {
        await _api.tokens.saveTokens(
          accessToken: access,
          refreshToken: refresh,
        );
        _retryAt = null;
        return;
      }
      throw const MemberApiException(
        'INVALID_RESPONSE',
        'Invalid guest session.',
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 429) {
        final delay = int.tryParse(
          e.response?.headers.value('retry-after') ?? '',
        );
        _retryAt = _now().add(
          Duration(seconds: delay != null && delay > 0 ? delay : 60),
        );
      }
      throw MemberApiException.fromDio(e);
    }
  }
}
