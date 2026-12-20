import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../app/theme/app_gradients.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/network/member_api.dart';
import '../../auth/data/consent_service.dart';
import '../../auth/presentation/terms_agreement_screen.dart';
import '../../room/data/room_repository.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    this.resumeSession = false,
    this.repository,
  });

  final bool resumeSession;
  final RoomRepository? repository;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  bool _resuming = false;
  bool _redirecting = false;

  @override
  void initState() {
    super.initState();
    _resuming = widget.resumeSession;
    if (widget.resumeSession) _resume();
  }

  Future<void> _resume() async {
    try {
      final repo = widget.repository ?? RoomRepository(memberApi);
      if (!await repo.api.hasSession || !mounted) return;
      final me = await repo.me();
      if (!mounted ||
          GoRouter.of(context).routeInformationProvider.value.uri.path !=
              AppRoutes.onboarding) {
        return;
      }
      _redirecting = true;
      final done = me['onboardingStep'] == 'DONE';
      // 가입을 마친 회원도 필수 동의가 서버에 없으면 약관 동의부터 받아요. (동의 기능 이전 가입자)
      // 가입이 덜 끝난 계정은 회원 설정 경로가 확인해요.
      if (done && ConsentStatus.fromMe(me)?.hasMissing == true) {
        context.go(TermsNext.termsRoute(TermsNext.room));
        return;
      }
      context.go(done ? AppRoutes.room : AppRoutes.memberSetup);
    } catch (_) {
      // Offline sessions can retry through login; never erase stored room data.
    } finally {
      if (mounted && !_redirecting) setState(() => _resuming = false);
    }
  }

  void _goToGuestIntro() {
    context.go(AppRoutes.guestIntro);
  }

  @override
  Widget build(BuildContext context) {
    if (_resuming) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppGradients.onboarding),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final screenHeight = math.max(constraints.maxHeight, 680.0);

              return SingleChildScrollView(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: SizedBox(
                      height: screenHeight,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 12),

                            _buildHeader(),

                            Expanded(child: _buildRoomImage()),

                            _buildDescription(),

                            const SizedBox(height: 42),

                            _buildButtons(),

                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Image.asset(
        'assets/images/onboarding_logo.png',
        width: 120.26,
        height: 23.6,
        fit: BoxFit.contain,
      ),
    );
  }

  Widget _buildRoomImage() {
    return Center(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final imageSize = math.min(
            constraints.maxWidth,
            constraints.maxHeight,
          );

          return SizedBox(
            width: imageSize,
            height: imageSize,
            child: Image.asset(
              'assets/images/onboarding_room_on.png',
              fit: BoxFit.contain,
            ),
          );
        },
      ),
    );
  }

  Widget _buildDescription() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '취향을 모으는 가장 나다운 방법',
          style: AppTextStyles.head1.copyWith(color: AppColors.textPrimary),
        ),

        const SizedBox(height: 12),

        Text(
          '점점 잊혀가는 나의 취향을\n'
          '나만의 방에 하나씩 기록해두세요',
          style: AppTextStyles.body2.copyWith(
            color: AppColors.onboardingTextSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildButtons() {
    return Column(
      children: [
        AppButton(
          label: '비회원으로 시작하기',
          variant: AppButtonVariant.guest,
          width: double.infinity,
          height: 53,
          textStyle: AppTextStyles.head3.copyWith(fontWeight: FontWeight.w400),
          onPressed: _goToGuestIntro,
        ),

        const SizedBox(height: 8),

        AppButton(
          label: '로그인',
          variant: AppButtonVariant.login,
          width: double.infinity,
          height: 53,
          textStyle: AppTextStyles.head3.copyWith(fontWeight: FontWeight.w400),
          onPressed: () => context.go(AppRoutes.login),
        ),
      ],
    );
  }
}
