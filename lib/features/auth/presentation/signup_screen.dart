import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_notice.dart';
import '../data/consent_service.dart';
import '../data/consent_store.dart';
import '../data/models/login_response.dart';
import '../data/models/onboarding_step.dart';
import '../data/models/signup_request.dart';
import '../data/signup_service.dart';
import 'widgets/login_style.dart';
import 'widgets/signup_form.dart';
import 'widgets/signup_style.dart';

/// 회원가입 화면 (피그마 '회원가입 (한 화면)')
/// 닉네임, 아이디, 비밀번호, 이메일 인증을 한 화면에서 받아요.
/// 뒤로가기: 로그인 화면
class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key, this.service, this.consents});

  /// 테스트에서 가짜 서비스를 넣을 수 있어요. 없으면 실제 서버(ApiSignupService).
  final SignupService? service;

  /// 가입을 마치면 약관 화면에서 받은 동의를 서버에 저장해요. 테스트에서 바꿔 끼워요.
  final ConsentService? consents;

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  late final SignupService _service = widget.service ?? ApiSignupService();

  /// 가입 요청과 이어지는 동의 저장이 끝나기 전이면 true. 이때는 화면을 나갈 수 없어요.
  /// - 나간 뒤 다른 계정으로 로그인했는데 늦게 온 가입 응답이 그 토큰을 덮어쓰지 않게 해요. (PR #14 리뷰)
  /// - 동의를 저장하는 중에 나가지 않게 해요. (PR #32 리뷰)
  bool _signingUp = false;

  void _onBack() {
    if (_signingUp) {
      showAppNotice(context, '가입을 처리하고 있어요. 잠시만 기다려 주세요.');
      return;
    }
    FocusScope.of(context).unfocus();
    // 가입을 그만두면 이번 동의도 끝나요. 다시 가입하려면 약관 화면부터 해요.
    SignupConsent.clear();
    context.go(AppRoutes.login);
  }

  Future<void> _signup(SignupRequest request) async {
    _signingUp = true;
    final LoginResponse response;
    try {
      response = await _service.signup(request);
      // 가입하면 로그인된 상태라, 약관 화면에서 받은 동의를 이제 서버에 저장해요.
      // 저장하지 못해도 회원 설정에 들어갈 때 약관 화면에서 한 번 더 동의받을 뿐이에요.
      final aiPhoto = SignupConsent.aiPhoto;
      SignupConsent.clear();
      try {
        await (widget.consents ?? consentService).agree(aiPhoto: aiPhoto);
      } catch (_) {}
    } finally {
      _signingUp = false;
    }
    if (!mounted) return;
    // 가입하면 바로 로그인된 상태예요. (UT 피드백: 가입 후 다시 로그인해야 함)
    // 이동은 로그인 성공 때와 같아요: 다 끝난 계정 → 마이홈, 아니면 → 회원 설정
    // TODO(router): 비회원 데이터가 있으면 회원 전환 팝업 먼저 (비회원 정책 10번)
    showAppNotice(context, '회원가입이 완료됐어요.');
    context.go(
      response.onboardingStep == OnboardingStep.done
          ? AppRoutes.room
          // 가입 마지막 단계: 날씨 지역을 고른 뒤 회원 설정으로 가요.
          : AppRoutes.weatherRegion,
    );
  }

  @override
  Widget build(BuildContext context) {
    // 안드로이드 뒤로가기 버튼도 화면의 ← 버튼과 똑같이 동작하게 해요.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: SafeArea(
          child: Column(
            children: [
              _TopBar(onBack: _onBack),
              Expanded(
                child: SignupForm(service: _service, onSubmit: _signup),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 상단 바: 높이 52, 왼쪽 ←, 가운데 '회원가입'
class _TopBar extends StatelessWidget {
  const _TopBar({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: SignupStyle.topBarHeight,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 4),
              child: IconButton(
                tooltip: '뒤로가기',
                padding: EdgeInsets.zero,
                icon: SvgPicture.asset(
                  'assets/images/img_common_back.svg',
                  width: LoginStyle.backIconSize,
                  height: LoginStyle.backIconSize,
                ),
                onPressed: onBack,
              ),
            ),
          ),
          Text('회원가입', style: SignupStyle.title),
        ],
      ),
    );
  }
}
