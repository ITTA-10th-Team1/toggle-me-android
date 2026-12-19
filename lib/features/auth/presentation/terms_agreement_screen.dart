import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/member_api.dart';
import '../../../core/widgets/app_notice.dart';
import '../data/consent_terms.dart';
import '../data/consent_store.dart';
import 'terms_detail_screen.dart';
import 'widgets/primary_button.dart';
import 'widgets/terms_widgets.dart';

/// 어떤 가입 전에 동의를 받는지
enum TermsPurpose {
  /// 자체 회원가입: 동의하면 가입 입력 화면으로
  localSignup,

  /// 로그인했는데 아직 프로필 설정 전인 계정 (주로 카카오·구글 첫 로그인).
  /// 카카오·구글은 서버가 로그인과 동시에 자동 가입시켜서, 가입 전에 물어볼 수 없어요.
  /// 이미 로그인된 상태라 동의하면 날씨 지역 → 프로필 설정으로, 거부하고 나가면 로그아웃해요.
  // TODO(api): 서버가 동의 기록을 주면, 이미 동의한 계정(자체 가입 후 프로필 설정을 안 끝낸 경우)은 건너뛰기
  afterLogin,
}

/// 약관 동의 (피그마 '약관 동의 · 처음', '약관 동의 · 모두 체크')
/// - 모든 항목이 필수라서, 전부 체크해야 [동의하고 시작하기]가 켜져요.
/// - 항목의 > 를 눌러 상세를 보고 [확인]을 누르면 그 항목이 체크돼요.
// TODO(api): 동의 기록(항목, 약관 버전, 시각)을 서버에 저장하는 API가 생기면 연결
class TermsAgreementScreen extends StatefulWidget {
  const TermsAgreementScreen({
    super.key,
    required this.purpose,
    this.logout,
    this.consentStore = const ConsentStore(),
  });

  final TermsPurpose purpose;

  /// 로그인 후 동의([TermsPurpose.afterLogin])에서 동의하지 않고 나갈 때 부르는 로그아웃.
  /// 테스트에서 바꿔 끼워요. 없으면 실제 로그아웃(memberApi.logout).
  final Future<void> Function()? logout;

  /// '동의함' 표시를 남기는 곳. [동의하고 시작하기]에서 남기고, 로그인 후 동의를 그만두면 지워요.
  final ConsentStore consentStore;

  @override
  State<TermsAgreementScreen> createState() => _TermsAgreementScreenState();
}

class _TermsAgreementScreenState extends State<TermsAgreementScreen> {
  final _agreed = <ConsentItem>{};

  /// 동의하지 않고 로그아웃하는 중
  bool _leaving = false;

  bool get _allAgreed => _agreed.length == ConsentItem.values.length;

  void _toggleAll() {
    setState(() {
      if (_allAgreed) {
        _agreed.clear();
      } else {
        _agreed.addAll(ConsentItem.values);
      }
    });
  }

  void _toggle(ConsentItem item) {
    setState(() {
      if (!_agreed.remove(item)) _agreed.add(item);
    });
  }

  Future<void> _openDetail(ConsentItem item) async {
    final detail = item.detail;
    if (detail == null) return;
    final confirmed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => TermsDetailScreen(detail: detail)),
    );
    if (confirmed == true && mounted) setState(() => _agreed.add(item));
  }

  Future<void> _start() async {
    if (!_allAgreed || _leaving) return;
    // 자체 가입: 이번 가입 흐름에만 동의를 남겨요. (기기 표시는 가입을 마칠 때 남겨요)
    if (widget.purpose == TermsPurpose.localSignup) {
      SignupConsent.agree();
      context.go(AppRoutes.signup);
      return;
    }
    // 로그인 후 동의: 동의 표시를 남겨야 회원 설정 경로에 들어갈 수 있어요.
    try {
      await widget.consentStore.markAgreed();
    } catch (_) {
      if (mounted) {
        showAppNotice(context, const ConsentStoreException().toString());
      }
      return;
    }
    if (!mounted) return;
    // 가입 마지막 단계(날씨 지역)를 거쳐 회원 설정으로 가요.
    context.go(AppRoutes.weatherRegion);
  }

  /// 뒤로가기: 로그인 화면으로.
  /// 로그인 후 동의는 이미 로그인된 상태라, 동의하지 않고 나가면 로그아웃도 해요.
  Future<void> _goBack() async {
    if (_leaving) return;
    SignupConsent.clear(); // 가입을 그만둬요
    if (widget.purpose == TermsPurpose.afterLogin) {
      setState(() => _leaving = true);
      try {
        await (widget.logout ?? memberApi.logout)();
      } catch (_) {
        // 서버 요청이 실패해도 기기의 토큰은 지워졌어요. (MemberApi.logout의 finally)
      }
      try {
        await widget.consentStore.revoke();
      } catch (_) {
        // 로그아웃해서 토큰이 없으니 회원 설정에 들어갈 수 없어요.
      }
    }
    if (mounted) context.go(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TermsTopBar(onBack: _goBack),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    TermsStyle.sidePadding,
                    12,
                    TermsStyle.sidePadding,
                    24,
                  ),
                  children: [
                    const Text(
                      '토글미를 시작하려면\n아래 내용에 동의해주세요',
                      style: TermsStyle.title,
                    ),
                    const SizedBox(height: 32),
                    _AllAgreeBox(checked: _allAgreed, onTap: _toggleAll),
                    const SizedBox(height: 12),
                    for (final item in ConsentItem.values)
                      _ItemRow(
                        item: item,
                        checked: _agreed.contains(item),
                        onToggle: () => _toggle(item),
                        onOpenDetail: item.detail == null
                            ? null
                            : () => _openDetail(item),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  TermsStyle.sidePadding,
                  8,
                  TermsStyle.sidePadding,
                  16,
                ),
                child: PrimaryButton(
                  text: '동의하고 시작하기',
                  onPressed: _allAgreed && !_leaving ? _start : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 체크 표시: 꺼지면 회색 테두리, 켜지면 검은 원 + 흰 체크
class _CheckMark extends StatelessWidget {
  const _CheckMark({required this.checked, this.size = 22});

  final bool checked;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Icon(
      checked ? Icons.check_circle : Icons.check_circle_outline,
      size: size,
      color: checked ? AppColors.textPrimary : AppColors.border,
    );
  }
}

/// 회색 상자: 전체 동의하기
class _AllAgreeBox extends StatelessWidget {
  const _AllAgreeBox({required this.checked, required this.onTap});

  final bool checked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.fieldBackground,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          child: Row(
            children: [
              _CheckMark(checked: checked, size: 24),
              const SizedBox(width: 10),
              const Text(
                '전체 동의하기',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 항목 한 줄: 체크 + (필수) 문구 + 상세 화살표
class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.checked,
    required this.onToggle,
    this.onOpenDetail,
  });

  final ConsentItem item;
  final bool checked;
  final VoidCallback onToggle;
  final VoidCallback? onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final openDetail = onOpenDetail;
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  _CheckMark(checked: checked),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          const TextSpan(
                            text: '(필수) ',
                            style: TextStyle(color: TermsStyle.accent),
                          ),
                          TextSpan(text: item.label),
                        ],
                      ),
                      style: TermsStyle.item,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (openDetail != null)
          IconButton(
            tooltip: '${item.label} 자세히 보기',
            onPressed: openDetail,
            icon: const Icon(Icons.chevron_right, color: TermsStyle.gray),
          ),
      ],
    );
  }
}
