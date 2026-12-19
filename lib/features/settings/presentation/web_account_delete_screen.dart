import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/widgets/app_notice.dart';
import '../../auth/data/models/auth_error_code.dart';
import '../../auth/presentation/widgets/login_style.dart';
import '../../auth/presentation/widgets/login_text_field.dart';
import '../../auth/presentation/widgets/primary_button.dart';
import '../../auth/presentation/widgets/social_login_button.dart';
import '../data/google_id_token_source.dart';
import '../data/kakao_web_auth.dart';
import '../data/web_account_delete_service.dart';
import 'widgets/settings_dialogs.dart';

/// 웹 회원 탈퇴 화면 (www.toggleme.site/#/delete-account)
///
/// 스토어 정책상 앱을 지운 사람도 탈퇴할 수 있어야 해서 웹에 둬요.
/// 모양은 로그인 화면, 확인 팝업은 설정의 회원 탈퇴와 같아요.
/// - 아이디 계정: 아이디·비밀번호 입력 → [탈퇴하기]
/// - 구글 계정: 구글 버튼으로 본인 확인
/// - 카카오 계정: 카카오 로그인 페이지에 두 번 다녀와요.
///   1) 로그인용 인가 코드 → 로그인  2) 본인 확인용 인가 코드 → 탈퇴
///   (인가 코드는 한 번만 쓸 수 있어서 두 번 받아요. 두 번째는 바로 돌아와요)
class WebAccountDeleteScreen extends StatefulWidget {
  const WebAccountDeleteScreen({
    super.key,
    this.service,
    this.google,
    this.kakao,
  });

  final WebAccountDeleteService? service;
  final GoogleIdTokenSource? google;
  final KakaoWebAuth? kakao;

  @override
  State<WebAccountDeleteScreen> createState() => _WebAccountDeleteScreenState();
}

class _WebAccountDeleteScreenState extends State<WebAccountDeleteScreen> {
  static const _kakaoUnavailableMessage =
      '카카오 계정은 토글미 앱의 설정 > 회원 탈퇴에서 탈퇴해 주세요.';
  static const _googleUnavailableMessage =
      '구글 계정은 토글미 앱의 설정 > 회원 탈퇴에서 탈퇴해 주세요.';

  final _idController = TextEditingController();
  final _passwordController = TextEditingController();
  late final _service = widget.service ?? ApiWebAccountDeleteService();
  late final _google = widget.google ?? GoogleIdTokenSource();
  late final _kakao = widget.kakao ?? KakaoWebAuth();
  StreamSubscription<String>? _googleTokens;

  bool _googleReady = false;
  bool _isLoading = false;
  bool _deleted = false;

  bool get _canDelete =>
      _idController.text.trim().isNotEmpty &&
      _passwordController.text.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _idController.addListener(_onInputChanged);
    _passwordController.addListener(_onInputChanged);
    _prepareGoogle();
    final kakaoReturn = _kakao.takeReturn();
    if (kakaoReturn != null) {
      // 첫 화면을 그린 뒤 처리해요. (안내 문구를 띄우려면 화면이 있어야 해요)
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _onKakaoReturn(kakaoReturn),
      );
    }
  }

  void _onInputChanged() => setState(() {});

  @override
  void dispose() {
    _googleTokens?.cancel();
    _idController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ───────── 동작 ─────────

  /// 구글 버튼 준비. 실패하면 일반 버튼을 보여주고 앱 탈퇴를 안내해요.
  Future<void> _prepareGoogle() async {
    if (!_google.isAvailable) return;
    try {
      await _google.initialize();
    } catch (_) {
      return;
    }
    if (!mounted) return;
    _googleTokens = _google.idTokens.listen(
      _onGoogleToken,
      onError: _onGoogleError,
    );
    setState(() => _googleReady = true);
  }

  void _onGoogleToken(String idToken) {
    if (_isLoading || _deleted) return;
    _confirmAndDelete(() => _service.deleteWithGoogle(idToken));
  }

  void _onGoogleError(Object error) {
    // 구글 창을 닫았을 때는 아무 안내 없이 그대로 있어요. (로그인 화면과 같은 규칙)
    if (error is GoogleSignInException &&
        error.code == GoogleSignInExceptionCode.canceled) {
      return;
    }
    _showMessage('구글 본인 확인을 하지 못했어요. 다시 시도해 주세요.');
  }

  /// 카카오 버튼: 확인 팝업 → 카카오 로그인 페이지로 (1단계)
  Future<void> _onKakaoPressed() async {
    if (_isLoading) return;
    if (!_kakao.isAvailable) {
      _showMessage(_kakaoUnavailableMessage);
      return;
    }
    if (!await _confirm() || !mounted) return;
    _kakao.clear();
    setState(() => _isLoading = true);
    _kakao.authorize(KakaoDeleteStep.login);
  }

  /// 카카오 로그인 페이지에서 돌아왔을 때
  Future<void> _onKakaoReturn(Map<String, String> query) async {
    final step = _kakao.consumeState(query['state']);
    final code = query['code'];

    // 내가 보낸 요청이 아니거나(state 불일치·이미 씀), 카카오 창에서 취소했으면
    // 보관한 값을 지우고 처음 화면에 그대로 있어요. (취소는 안내 없음, 로그인 화면과 같은 규칙)
    if (step == null || code == null || code.isEmpty) {
      _kakao.clear();
      if (step != null && query['error'] != 'access_denied') {
        _showMessage('카카오 본인 확인을 하지 못했어요. 다시 시도해 주세요.');
      }
      return;
    }

    switch (step) {
      case KakaoDeleteStep.login:
        // 1단계: 로그인해서 받은 토큰을 잠깐 보관하고, 본인 확인용 코드를 받으러 가요.
        setState(() => _isLoading = true);
        try {
          final accessToken = await _service.loginWithKakaoCode(
            code: code,
            redirectUri: _kakao.redirectUri,
          );
          _kakao.keepAccessToken(accessToken);
          _kakao.authorize(KakaoDeleteStep.delete);
        } on AuthException catch (e) {
          _kakao.clear();
          _showMessage(e.message);
          if (mounted) setState(() => _isLoading = false);
        } catch (_) {
          _kakao.clear();
          _showMessage('탈퇴 중 문제가 생겼어요. 다시 시도해 주세요.');
          if (mounted) setState(() => _isLoading = false);
        }
      case KakaoDeleteStep.delete:
        // 2단계: 보관한 토큰 + 새 인가 코드로 탈퇴 (확인 팝업은 1단계 전에 봤어요)
        final accessToken = _kakao.takeAccessToken();
        if (accessToken == null) {
          _showMessage('탈퇴를 마치지 못했어요. 처음부터 다시 시도해 주세요.');
          return;
        }
        await _runDelete(
          () => _service.deleteWithKakaoCode(
            accessToken: accessToken,
            code: code,
            redirectUri: _kakao.redirectUri,
          ),
        );
    }
  }

  void _onDeletePressed() {
    if (_isLoading || !_canDelete) return;
    FocusScope.of(context).unfocus();
    final loginId = _idController.text.trim();
    final password = _passwordController.text;
    _confirmAndDelete(
      () => _service.deleteWithPassword(loginId: loginId, password: password),
    );
  }

  /// 설정의 회원 탈퇴와 같은 확인 팝업
  Future<bool> _confirm() => showSettingsConfirmDialog(
    context,
    title: '정말 탈퇴할까요?',
    message: '기록과 방이 모두 삭제되고\n되돌릴 수 없어요',
    confirmText: '탈퇴하기',
  );

  /// 확인 팝업 → 탈퇴 요청
  Future<void> _confirmAndDelete(Future<void> Function() delete) async {
    if (!await _confirm() || !mounted || _isLoading) return;
    await _runDelete(delete);
  }

  /// 탈퇴 요청. 성공하면 완료 화면, 실패하면 안내 문구
  Future<void> _runDelete(Future<void> Function() delete) async {
    setState(() => _isLoading = true);
    try {
      await delete();
      if (!mounted) return;
      _passwordController.clear();
      setState(() => _deleted = true);
    } on AuthException catch (e) {
      if (!mounted) return;
      // 로그인 화면과 같은 규칙: 아이디는 남기고 비밀번호만 지워요.
      if (e.code == AuthErrorCode.credentialsInvalid) {
        _passwordController.clear();
      }
      _showMessage(e.message);
    } catch (_) {
      _showMessage('탈퇴 중 문제가 생겼어요. 다시 시도해 주세요.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    showAppNotice(context, message);
  }

  // ───────── 화면 ─────────

  /// 웹 큰 화면에서도 휴대폰 화면처럼 가운데 좁게 보여줘요.
  static const _maxWidth = 480.0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxWidth),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                LoginStyle.screenPadding,
                LoginStyle.backToLogo,
                LoginStyle.screenPadding,
                24,
              ),
              child: _deleted ? _buildDone() : _buildForm(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader('앱이 없어도 여기서\n토글미 계정을 탈퇴할 수 있어요'),
        const SizedBox(height: 24),
        const _DeleteInfo(),
        const SizedBox(height: 28),
        LoginTextField(
          controller: _idController,
          hintText: '아이디 입력',
          icon: Icons.person_outline,
          keyboardType: TextInputType.text,
          textInputAction: TextInputAction.next,
          // 로그인 화면과 같아요: 영문 소문자, 숫자만 입력돼요.
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[a-z0-9]')),
          ],
        ),
        const SizedBox(height: LoginStyle.idToPassword),
        LoginTextField(
          controller: _passwordController,
          hintText: '비밀번호 입력',
          icon: Icons.lock_outline,
          isPassword: true,
          textInputAction: TextInputAction.done,
          inputFormatters: [LengthLimitingTextInputFormatter(72)],
          onFieldSubmitted: (_) => _onDeletePressed(),
        ),
        const SizedBox(height: LoginStyle.findToLogin),
        PrimaryButton(
          text: '탈퇴하기',
          isLoading: _isLoading,
          onPressed: _canDelete ? _onDeletePressed : null,
        ),
        const SizedBox(height: LoginStyle.loginToSns),
        _buildSocialSection(),
      ],
    );
  }

  Widget _buildHeader(String intro) {
    return Padding(
      padding: const EdgeInsets.only(left: LoginStyle.headerInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Image.asset(
            'assets/images/img_login_logo.png',
            width: LoginStyle.logoWidth,
            height: LoginStyle.logoHeight,
            fit: BoxFit.contain,
            alignment: Alignment.centerLeft,
            semanticLabel: 'Toggle me',
          ),
          const SizedBox(height: LoginStyle.logoToIntro),
          Text(intro, style: LoginStyle.intro),
        ],
      ),
    );
  }

  Widget _buildSocialSection() {
    return Column(
      children: [
        Text('SNS로 가입했다면', style: LoginStyle.sns),
        const SizedBox(height: LoginStyle.snsToKakao),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SocialLoginButton(
              type: SocialType.kakao,
              onPressed: _onKakaoPressed,
            ),
            const SizedBox(width: LoginStyle.socialGap),
            _googleReady
                ? SizedBox.square(
                    dimension: LoginStyle.socialButtonSize,
                    child: Center(child: _google.buildButton()),
                  )
                : SocialLoginButton(
                    type: SocialType.google,
                    onPressed: () => _showMessage(_googleUnavailableMessage),
                  ),
          ],
        ),
      ],
    );
  }

  Widget _buildDone() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [_buildHeader('탈퇴했어요.\n그동안 토글미를 이용해 주셔서 감사해요.')],
    );
  }
}

/// 탈퇴하면 어떻게 되는지 (스토어 정책: 지우는 정보와 보관 기간 안내)
// TODO(policy): 보관 기간은 이용약관 초안 기준이에요. 확정되면 맞추기
class _DeleteInfo extends StatelessWidget {
  const _DeleteInfo();

  static const _lines = [
    '아이디, 닉네임, 내가 남긴 기록과 방이 바로 삭제되고 되돌릴 수 없어요.',
    '삭제된 정보는 서버 백업에 최대 7일 남았다가 지워져요.',
    '다른 이용자가 내 계정을 신고한 내역은 분쟁 대응을 위해 1년 동안 보관해요.',
  ];

  @override
  Widget build(BuildContext context) {
    final style = LoginStyle.signUpQuestion.copyWith(height: 1.5);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: LoginStyle.headerInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in _lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('·  ', style: style),
                  Expanded(child: Text(line, style: style)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
