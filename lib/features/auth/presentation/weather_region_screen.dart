import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/member_api.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_notice.dart';
import '../../room/data/weather_region_store.dart';
import '../../settings/presentation/widgets/weather_region_picker.dart';
import 'widgets/login_style.dart';
import 'widgets/primary_button.dart';
import 'widgets/terms_widgets.dart';

/// 누가 지역을 고르는지
enum WeatherRegionPurpose {
  /// 가입 마지막 단계: 고른 지역을 내 계정 자리에 저장하고 회원 설정(자동)으로
  signup,

  /// 비회원 시작: 비회원 자리에 저장하고 비회원 방으로
  guest,
}

/// 날씨 지역 선택 (피그마 '날씨 지역 선택 · 가입', '날씨 지역 선택 · 비회원')
/// - GPS를 쓰지 않고, 사용자가 시·도 → 시·군·구를 직접 골라요.
/// - 고른 지역은 기기에만 저장해요. (WeatherRegionStore, 서버에는 저장하지 않음)
/// - [건너뛰기]는 날씨 효과 없이 시작해요. 나중에 설정 > 날씨 맞춤 배경에서 고를 수 있어요.
class WeatherRegionScreen extends StatefulWidget {
  const WeatherRegionScreen({
    super.key,
    required this.purpose,
    this.readMemberId,
    this.store = const WeatherRegionStore(),
  });

  final WeatherRegionPurpose purpose;

  /// 가입 단계에서 지역을 저장할 내 회원 번호. 테스트에서 바꿔 끼워요.
  /// 없으면 서버에 물어봐요. (GET /api/v1/members/me)
  final Future<int> Function()? readMemberId;

  final WeatherRegionStore store;

  @override
  State<WeatherRegionScreen> createState() => _WeatherRegionScreenState();
}

class _WeatherRegionScreenState extends State<WeatherRegionScreen> {
  WeatherRegion? _region;
  bool _saving = false;

  bool get _isGuest => widget.purpose == WeatherRegionPurpose.guest;

  /// 다음 화면: 가입은 회원 설정(자동으로 방 만들기), 비회원은 비회원 방
  String get _nextRoute =>
      _isGuest ? '${AppRoutes.room}?guest=1' : AppRoutes.memberSetup;

  static Future<int> _readMyMemberId() async {
    final me = await memberApi.request('GET', '/api/v1/members/me');
    if (me case {'memberId': final num id}) return id.toInt();
    throw const FormatException('회원 정보를 읽지 못했어요.');
  }

  Future<void> _start() async {
    final region = _region;
    if (region == null || _saving) return;
    setState(() => _saving = true);
    try {
      final memberId = _isGuest
          ? null
          : await (widget.readMemberId ?? _readMyMemberId)();
      await widget.store.save(region, memberId: memberId);
      if (mounted) context.go(_nextRoute);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppNotice(context, '지역을 저장하지 못했어요. 잠시 후 다시 시도해 주세요.');
    }
  }

  /// 건너뛰기: 날씨 효과 없이 시작해요.
  /// 전에 골라둔 지역이 남아 있으면(비회원 재진입, 가입을 다 못 끝내고 다시 로그인) 지워요.
  /// 지우다 실패해도 가입·시작은 막지 않고 다음 화면으로 가요.
  Future<void> _skip() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final memberId = _isGuest
          ? null
          : await (widget.readMemberId ?? _readMyMemberId)();
      await widget.store.save(null, memberId: memberId);
    } catch (_) {
      // 회원 번호를 못 읽었거나 저장소 오류. 새 계정은 지울 지역이 없어서 괜찮아요.
    }
    if (mounted) context.go(_nextRoute);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // 가입은 이미 계정이 만들어진 마지막 단계라 뒤로 가지 않아요.
      // 비회원은 비회원 안내 화면으로 돌아가요.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isGuest && !_saving) context.go(AppRoutes.guestIntro);
      },
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: TermsStyle.sidePadding,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(top: 64, bottom: 24),
                    children: [
                      const Text(
                        '어느 지역 날씨를\n방에 보여줄까요?',
                        style: TermsStyle.title,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _isGuest ? '비회원도 날씨를 볼 수 있어요.' : '가입 마지막 단계예요.',
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 32),
                      WeatherRegionPicker(
                        onChanged: (region) => setState(() => _region = region),
                      ),
                    ],
                  ),
                ),
                Text(
                  // 비회원은 서버 계정이 날씨를 쓸 때만 생겨서, 건너뛰면 설정 화면을 열 수 없어요.
                  // 그래서 비회원에게는 로그인 후에 고를 수 있다고 안내해요.
                  // TODO(design): 비회원용 문구 디자이너 확인
                  _isGuest
                      ? '건너뛰면 날씨 효과 없이 시작해요.\n로그인하면 설정 > 날씨 맞춤 배경에서 고를 수 있어요.'
                      : '건너뛰면 날씨 효과 없이 시작해요.\n나중에 설정 > 날씨 맞춤 배경에서 고를 수 있어요.',
                  textAlign: TextAlign.center,
                  style: TermsStyle.small,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: '건너뛰기',
                        variant: AppButtonVariant.primary,
                        width: double.infinity,
                        height: LoginStyle.controlHeight,
                        backgroundColor: AppColors.fieldBackground,
                        textStyle: LoginStyle.loginButton.copyWith(
                          color: AppColors.textSecondary,
                        ),
                        onPressed: _saving ? null : _skip,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: PrimaryButton(
                        text: '시작하기',
                        isLoading: _saving,
                        onPressed: _region == null ? null : _start,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
