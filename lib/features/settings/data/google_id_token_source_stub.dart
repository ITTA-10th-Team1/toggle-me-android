import 'package:flutter/widgets.dart';

import 'google_id_token_source.dart';

/// 앱(Android·iOS)과 테스트용: 웹 탈퇴 화면은 웹에서만 구글 버튼을 써요.
class PlatformGoogleIdTokenSource implements GoogleIdTokenSource {
  @override
  bool get isAvailable => false;

  @override
  Future<void> initialize() async {}

  @override
  Stream<String> get idTokens => const Stream.empty();

  @override
  Widget buildButton() => const SizedBox.shrink();
}
