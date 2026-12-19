import '../../../core/widgets/app_notice.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../data/auth_service.dart';
import '../data/google_auth_client.dart';
import '../data/kakao_auth_client.dart';
import '../data/models/auth_error_code.dart';
import '../data/models/login_response.dart';
import '../data/models/onboarding_step.dart';
import 'widgets/login_style.dart';
import 'widgets/login_text_field.dart';
import 'widgets/primary_button.dart';
import 'widgets/social_login_button.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.authService, this.onAuthenticated});

  final AuthService? authService;
  final ValueChanged<LoginResponse>? onAuthenticated;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // 피그마 '로그인 (카카오·구글)': 카카오와 구글만 보여줘요.
  // 네이버 버튼 코드는 그대로 있어서, 나중에 이 목록에 추가하면 다시 보여요.
  static const _visibleSocialTypes = [SocialType.kakao, SocialType.google];

  final _formKey = GlobalKey<FormState>();
  final _idController = TextEditingController();
  final _passwordController = TextEditingController();
  late final _authService = widget.authService ?? AuthService();

  bool _isLoading = false;

  // 화면설계서 8번: 아이디와 비밀번호가 모두 입력돼야 로그인 버튼 활성화
  bool get _canLogin =>
      _idController.text.trim().isNotEmpty &&
      _passwordController.text.isNotEmpty;

  @override
  void initState() {
    super.initState();
    // 글자를 입력할 때마다 화면을 다시 그려서 버튼 활성화 여부를 갱신해요.
    _idController.addListener(_onInputChanged);
    _passwordController.addListener(_onInputChanged);
  }

  void _onInputChanged() => setState(() {});

  @override
  void dispose() {
    _idController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ───────── 동작 ─────────

  Future<void> _onLoginPressed() async {
    if (_isLoading) return; // 요청 중 중복 클릭 방지
    FocusScope.of(context).unfocus(); // 키보드 내리기
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final response = await _authService.login(
        id: _idController.text.trim(),
        password: _passwordController.text,
      );
      _goNextScreen(response);
    } on AuthException catch (e) {
      if (!mounted) return;
      // 설계서 상태 3: 로그인 실패 → 아이디는 유지, 비밀번호만 초기화
      if (e.code == AuthErrorCode.credentialsInvalid) {
        _passwordController.clear();
      }
      _showMessage(e.message);
    } catch (e) {
      _showMessage('로그인 중 문제가 생겼어요.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _onSocialPressed(SocialType type) async {
    if (_isLoading) return; // 요청 중 중복 클릭 방지

    try {
      switch (type) {
        case SocialType.kakao:
          await _loginWithSocial(_authService.loginWithKakao);
        case SocialType.naver:
          await _authService.loginWithNaver();
        case SocialType.google:
          await _loginWithSocial(_authService.loginWithGoogle);
      }
    } on UnimplementedError catch (e) {
      _showMessage(e.message ?? '준비 중이에요.');
    } on KakaoWebLoginUnavailableException catch (e) {
      _showMessage(e.toString());
    } on KakaoAppKeyMissingException catch (e) {
      _showMessage(e.toString());
    } on GoogleLoginUnavailableException catch (e) {
      _showMessage(e.message);
    } on AuthException catch (e) {
      _showMessage(e.message);
    } catch (e) {
      _showMessage('로그인 중 문제가 생겼어요.');
    }
  }

  /// 카카오·구글 로그인 공통: 로딩 표시 → 로그인 → 다음 화면
  Future<void> _loginWithSocial(Future<LoginResponse?> Function() login) async {
    setState(() => _isLoading = true);
    try {
      final response = await login();
      // 설계서 상태 5: 인증 취소 → 오류 메시지 없이 로그인 화면 유지
      if (response == null) return;
      _goNextScreen(response);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// 로그인 성공 후 다음 화면으로 이동
  void _goNextScreen(LoginResponse response) {
    if (!mounted) return;
    if (widget.onAuthenticated != null) {
      widget.onAuthenticated!(response);
      return;
    }
    // Completed accounts can enter the main room without replacing the
    // login team's authentication or onboarding state model.
    if (response.onboardingStep == OnboardingStep.done) {
      context.go(AppRoutes.room);
      return;
    }
    // TODO(router): 프로필 설정/튜토리얼 경로 추가 후 onboardingStep별 분기
    //   OnboardingStep.profile   → 최초 프로필 설정
    //   OnboardingStep.furniture → 튜토리얼(가구 선택)
    // PROFILE/FURNITURE destinations still await their owning screens.
    context.go(AppRoutes.onboarding);
  }

  void _showMessage(String message) {
    if (!mounted) return;
    showAppNotice(context, message);
  }

  // ───────── 입력 검사 ─────────

  String? _validateId(String? value) {
    if (value == null || value.trim().isEmpty) return '아이디를 입력해주세요.';
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) return '비밀번호를 입력해주세요.';
    return null;
  }

  // ───────── 화면 ─────────

  /// 화면이 짧으면 줄어드는 여백 (UT 피드백: 갤럭시 S26 등에서 회원가입 버튼이 화면 밖으로 밀림)
  /// 공간이 넉넉하면 피그마 값 그대로, 모자라면 여백끼리 같은 비율로 줄어들어요.
  /// (flex를 여백 크기로 줘서, 큰 여백일수록 더 많이 줄어요.)
  static Widget _gap(double height) => Flexible(
    flex: height.round(),
    child: SizedBox(height: height),
  );

  /// 여백을 다 줄여도 이보다 짧으면 줄이지 않고 스크롤해요. (가로 화면 등)
  static const _minLayoutHeight = 600.0;

  @override
  Widget build(BuildContext context) {
    // 키보드가 올라와도 여백이 출렁이지 않게, 키보드를 뺀 화면 높이를 기준으로 해요.
    final media = MediaQuery.of(context);
    final screenHeight =
        media.size.height - media.padding.top - media.padding.bottom;
    final layoutHeight = screenHeight < _minLayoutHeight
        ? _minLayoutHeight
        : screenHeight;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: LoginStyle.screenPadding,
          ),
          child: Form(
            key: _formKey,
            child: SizedBox(height: layoutHeight, child: _buildContent()),
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildBackButton(),
        _gap(LoginStyle.backToLogo),
        _buildHeader(),
        _gap(LoginStyle.introToId),
        LoginTextField(
          controller: _idController,
          hintText: '아이디 입력',
          icon: Icons.person_outline,
          keyboardType: TextInputType.text,
          textInputAction: TextInputAction.next,
          // 화면설계서 4번: 영문 소문자(a~z), 숫자(0~9)만 입력 가능
          // 대문자, 공백, 특수문자는 눌러도 입력되지 않아요.
          // TODO: 백엔드 아이디 형식(이메일?) 팀 확인 후 맞추기
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[a-z0-9]')),
          ],
          validator: _validateId,
        ),
        const SizedBox(height: LoginStyle.idToPassword),
        LoginTextField(
          controller: _passwordController,
          hintText: '비밀번호 입력',
          icon: Icons.lock_outline,
          isPassword: true,
          textInputAction: TextInputAction.done,
          validator: _validatePassword,
          // 엔터를 누르면 바로 로그인해요.
          onFieldSubmitted: (_) {
            if (_canLogin) _onLoginPressed();
          },
        ),
        const SizedBox(height: LoginStyle.passwordToFind),
        _buildOptionsRow(),
        _gap(LoginStyle.findToLogin),
        PrimaryButton(
          text: '로그인',
          isLoading: _isLoading,
          // null을 넘기면 버튼이 비활성화(회색, 안 눌림)돼요.
          onPressed: _canLogin ? _onLoginPressed : null,
        ),
        _gap(LoginStyle.loginToSns),
        _buildSocialSection(),
        _gap(LoginStyle.kakaoToSignUp),
        _buildSignUpRow(),
        _gap(24),
      ],
    );
  }

  Widget _buildBackButton() {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: IconButton(
        tooltip: '뒤로가기',
        padding: EdgeInsets.zero,
        // 버튼 크기를 아이콘(36x36)에 딱 맞춰서, 아래 로고까지 여백 45가 정확해요.
        constraints: const BoxConstraints.tightFor(
          width: LoginStyle.backIconSize,
          height: LoginStyle.backIconSize,
        ),
        iconSize: LoginStyle.backIconSize,
        // 눈에 안 보이는 터치 여유 영역(48)을 없애서 실제 크기를 36으로 맞춰요.
        style: IconButton.styleFrom(
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: SvgPicture.asset(
          'assets/images/img_common_back.svg',
          width: LoginStyle.backIconSize,
          height: LoginStyle.backIconSize,
        ),
        onPressed: () => context.go(AppRoutes.onboarding),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.only(left: LoginStyle.headerInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 피그마 기준 250x49. 이미지 비율이 달라도 찌그러지지 않게 contain 사용.
          Image.asset(
            'assets/images/img_login_logo.png',
            width: LoginStyle.logoWidth,
            height: LoginStyle.logoHeight,
            fit: BoxFit.contain,
            alignment: Alignment.centerLeft,
            semanticLabel: 'Toggle me',
          ),
          const SizedBox(height: LoginStyle.logoToIntro),
          Text('취향을 기록하고 발견하는\n공간형 아카이빙 서비스', style: LoginStyle.intro),
        ],
      ),
    );
  }

  Widget _buildOptionsRow() {
    return Padding(
      padding: const EdgeInsets.only(right: LoginStyle.findInset),
      child: Row(
        children: [
          // Spacer: 빈 공간을 채워서 '아이디·비밀번호 찾기'를 오른쪽 끝으로 밀어줘요.
          const Spacer(),
          TextButton(
            onPressed: () => _showMessage('아이디·비밀번호 찾기는 준비 중이에요.'),
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text('아이디·비밀번호 찾기', style: LoginStyle.findAccount),
          ),
        ],
      ),
    );
  }

  Widget _buildSocialSection() {
    return Column(
      children: [
        Center(child: Text('SNS 간편 로그인', style: LoginStyle.sns)),
        const SizedBox(height: LoginStyle.snsToKakao),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: LoginStyle.socialGap,
          children: [
            for (final type in _visibleSocialTypes)
              SocialLoginButton(
                type: type,
                onPressed: () => _onSocialPressed(type),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildSignUpRow() {
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('계정이 없으신가요?', style: LoginStyle.signUpQuestion),
          TextButton(
            // 가입 전에 약관 동의부터 받아요.
            onPressed: () => context.go(AppRoutes.termsAgreement),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text('회원가입', style: LoginStyle.signUpLink),
          ),
        ],
      ),
    );
  }
}
