import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/network/member_api.dart';
import '../../../core/widgets/app_notice.dart';
import '../data/consent_service.dart';
import '../data/consent_store.dart';
import '../data/consent_terms.dart';
import 'terms_detail_screen.dart';
import 'widgets/primary_button.dart';
import 'widgets/terms_widgets.dart';

/// 어떤 가입 전에 동의를 받는지
enum TermsPurpose {
  /// 자체 회원가입: 동의하면 가입 입력 화면으로
  localSignup,

  /// 로그인했는데 서버에 필수 동의가 없는 계정.
  /// - 카카오·구글 첫 로그인: 서버가 로그인과 동시에 자동 가입시켜서, 가입 전에 물어볼 수 없어요.
  /// - 동의 기능이 생기기 전에 가입한 회원: 다음 로그인·앱 실행 때 한 번 동의받아요.
  /// 이미 로그인된 상태라 동의하면 서버에 저장하고 [TermsNext]로, 거부하고 나가면 로그아웃해요.
  afterLogin,
}

/// 로그인 후 약관 동의를 마치면 갈 곳
enum TermsNext {
  /// 가입 마지막 단계(날씨 지역) → 프로필 설정 (카카오·구글 첫 로그인)
  weather,

  /// 프로필 설정 (가입이 덜 끝난 계정)
  setup,

  /// 마이홈 (가입을 다 마친 계정)
  room;

  /// 로그인 후 약관 동의 주소. 동의하면 [next]로 가요.
  static String termsRoute(TermsNext next) => Uri(
    path: AppRoutes.termsAgreement,
    queryParameters: {
      'after': 'login',
      if (next != TermsNext.weather) 'next': next.name,
    },
  ).toString();

  /// 주소의 next 값을 읽어요. 없거나 모르는 값이면 [weather]
  static TermsNext parse(String? name) =>
      TermsNext.values.asNameMap()[name] ?? TermsNext.weather;

  String get route => switch (this) {
    TermsNext.weather => AppRoutes.weatherRegion,
    TermsNext.setup => AppRoutes.memberSetup,
    TermsNext.room => AppRoutes.room,
  };
}

/// 약관 동의 (피그마 '약관 동의 · 처음', '약관 동의 · 모두 체크')
/// - 필수 항목을 모두 체크해야 [동의하고 시작하기]가 켜져요. AI 사진 분석은 선택이에요.
/// - 항목의 > 를 눌러 상세를 보고 [확인]을 누르면 그 항목이 체크돼요.
/// - 로그인 후 동의는 [동의하고 시작하기]에서 서버에 동의를 저장해요.
///   (자체 가입은 아직 계정이 없어서, 가입을 마칠 때 저장해요)
class TermsAgreementScreen extends StatefulWidget {
  const TermsAgreementScreen({
    super.key,
    required this.purpose,
    this.next = TermsNext.weather,
    this.logout,
    this.consentStore = const ConsentStore(),
    this.consents,
  });

  final TermsPurpose purpose;

  /// 로그인 후 동의를 마치면 갈 곳
  final TermsNext next;

  /// 로그인 후 동의([TermsPurpose.afterLogin])에서 동의하지 않고 나갈 때 부르는 로그아웃.
  /// 테스트에서 바꿔 끼워요. 없으면 실제 로그아웃(memberApi.logout).
  final Future<void> Function()? logout;

  /// 기기의 '동의함' 표시. 로그인 후 동의를 그만두면 지워요.
  final ConsentStore consentStore;

  /// 서버에 동의를 저장하는 곳. 테스트에서 바꿔 끼워요. 없으면 실제 서버
  final ConsentService? consents;

  @override
  State<TermsAgreementScreen> createState() => _TermsAgreementScreenState();
}

class _TermsAgreementScreenState extends State<TermsAgreementScreen> {
  final _agreed = <ConsentItem>{};

  /// 동의하지 않고 로그아웃하는 중
  bool _leaving = false;

  /// 서버에 동의를 저장하는 중 (두 번 누르지 못하게 해요)
  bool _saving = false;

  /// 선택 항목까지 모두 체크했는지 (전체 동의하기 표시)
  bool get _allAgreed => _agreed.length == ConsentItem.values.length;

  /// 필수 항목을 모두 체크했는지 ([동의하고 시작하기])
  bool get _requiredAgreed =>
      ConsentItem.values.where((i) => i.isRequired).every(_agreed.contains);

  bool get _aiPhoto => _agreed.contains(ConsentItem.aiPhoto);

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
    if (!_requiredAgreed || _leaving || _saving) return;
    // 자체 가입: 아직 계정이 없어요. 이번 가입 흐름에만 동의를 남기고, 가입을 마칠 때 서버에 저장해요.
    if (widget.purpose == TermsPurpose.localSignup) {
      SignupConsent.agree(aiPhoto: _aiPhoto);
      context.go(AppRoutes.signup);
      return;
    }
    // 로그인 후 동의: 서버에 저장해야 기록을 올리고 회원 설정을 할 수 있어요.
    setState(() => _saving = true);
    try {
      await (widget.consents ?? consentService).agree(aiPhoto: _aiPhoto);
    } on MemberApiException catch (e) {
      if (mounted) showAppNotice(context, e.message);
      return;
    } catch (_) {
      if (mounted) {
        showAppNotice(context, const ConsentStoreException().toString());
      }
      return;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return;
    context.go(widget.next.route);
  }

  /// 뒤로가기: 로그인 화면으로.
  /// 로그인 후 동의는 이미 로그인된 상태라, 동의하지 않고 나가면 로그아웃도 해요.
  Future<void> _goBack() async {
    if (_leaving || _saving) return;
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
                  isLoading: _saving,
                  onPressed: _requiredAgreed && !_leaving && !_saving
                      ? _start
                      : null,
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
                          TextSpan(
                            text: item.isRequired ? '(필수) ' : '(선택) ',
                            style: TextStyle(
                              color: item.isRequired
                                  ? TermsStyle.accent
                                  : TermsStyle.gray,
                            ),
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
