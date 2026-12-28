import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_notice.dart';
import '../../auth/data/models/login_method.dart';
import '../../mypage/presentation/widgets/my_page_message.dart';
import '../../mypage/presentation/widgets/profile_photo.dart';
import '../../room/data/weather_region_store.dart';
import '../data/models/settings_account.dart';
import '../data/settings_service.dart';
import '../data/weather_region_models.dart';
import 'widgets/settings_dialogs.dart';
import 'widgets/settings_style.dart';
import 'widgets/settings_tiles.dart';
import 'widgets/settings_top_bar.dart';
import 'widgets/weather_region_sheet.dart';

/// 설정 화면
/// - 로그인 방식에 따라 보이는 줄이 달라요. (비밀번호 변경은 자체 로그인만, 로그아웃은 회원만)
/// - service를 안 넣으면 실제 서버를 써요. 테스트에서는 가짜 서비스를 넣어요.
// TODO(team): 날씨가 켜져 있을 때 지역만 바꾸는 '날씨 지역' 줄 추가 여부 (기획 제안, 팀 확인 필요)
//   지금은 끄고 다시 켜서 지역을 새로 골라요.
// TODO(api): 가입일(함께한 지 N일), 프로필 사진, 자체 계정 이메일은 서버가 주면 추가
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.service});

  final SettingsService? service;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final SettingsService _service = widget.service ?? ApiSettingsService();

  SettingsAccount? _account;
  String? _version;
  bool _isLoading = true;
  bool _loginRequired = false;
  String? _errorMessage;

  /// 로그아웃·탈퇴 요청 중이면 true. 화면을 잠가서 두 번 누르지 못하게 해요.
  bool _busy = false;

  /// 날씨 맞춤 배경 지역. null이면 꺼짐
  WeatherRegion? _weatherRegion;

  /// 날씨 지역을 저장하는 중이면 true. 스위치를 잠가요.
  bool _weatherSaving = false;

  /// AI 사진 분석 동의. null이면 스위치를 숨겨요. (비회원, 동의 기능 없는 서버)
  bool? _aiPhoto;

  /// AI 사진 분석 동의를 저장하는 중이면 true. 스위치를 잠가요.
  bool _aiPhotoSaving = false;

  @override
  void initState() {
    super.initState();
    _load();
    _loadVersion();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _loginRequired = false;
    });
    try {
      final account = await _service.load();
      if (!mounted) return;
      setState(() {
        _account = account;
        _aiPhoto = account.aiPhotoConsented;
      });
      _loadWeatherRegion(account);
    } on SettingsLoginRequiredException {
      if (!mounted) return;
      setState(() => _loginRequired = true);
    } on SettingsException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorMessage = const SettingsException().message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadVersion() async {
    try {
      final version = await _service.appVersion();
      if (mounted) setState(() => _version = version);
    } catch (_) {
      // 버전을 못 읽어도 설정은 쓸 수 있어요. 그 줄만 비워둬요.
    }
  }

  Future<void> _loadWeatherRegion(SettingsAccount account) async {
    try {
      final region = await _service.readWeatherRegion(account);
      if (mounted) setState(() => _weatherRegion = region);
    } catch (_) {
      // 못 읽으면 꺼진 것으로 보여줘요. 켜면 새로 고를 수 있어요.
    }
  }

  // ───────── 동작 ─────────

  /// 마이페이지로 가요. 거기서 프로필을 바꿨을 수 있어서, 돌아오면 카드를 새로 고쳐요.
  Future<void> _openMyPage() async {
    await context.push(AppRoutes.mypageFromSettings);
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    try {
      final account = await _service.load();
      if (mounted) setState(() => _account = account);
    } catch (_) {
      // 새로 고치지 못해도 보고 있던 설정 화면은 그대로 둬요.
    }
  }

  /// 날씨 맞춤 배경 켜고 끄기
  /// - 켜기: 지역 바텀시트를 띄워요. [저장]하면 켜지고, [취소]하면 꺼진 그대로예요.
  /// - 끄기: 저장된 지역을 지워서 방에서 날씨를 조회하지 않아요.
  Future<void> _toggleWeather(SettingsAccount account, bool turnOn) async {
    WeatherRegion? region;
    if (turnOn) {
      region = await showWeatherRegionSheet(context);
      if (region == null || !mounted) return;
    }
    setState(() => _weatherSaving = true);
    try {
      await _service.saveWeatherRegion(account, region);
      if (mounted) setState(() => _weatherRegion = region);
    } on SettingsException catch (e) {
      if (mounted) showAppNotice(context, e.message);
    } finally {
      if (mounted) setState(() => _weatherSaving = false);
    }
  }

  /// AI 사진 분석 동의 켜고 끄기. 끄면 기록할 때 AI 추천을 쓸 수 없어요.
  Future<void> _toggleAiPhoto(bool agreed) async {
    setState(() => _aiPhotoSaving = true);
    try {
      await _service.setAiPhotoConsent(agreed);
      if (mounted) setState(() => _aiPhoto = agreed);
    } on SettingsException catch (e) {
      if (mounted) showAppNotice(context, e.message);
    } finally {
      if (mounted) setState(() => _aiPhotoSaving = false);
    }
  }

  /// 뒤로가기: 들어온 화면으로. 바로 열렸으면 메인 홈으로.
  /// 로그아웃·탈퇴 요청 중에는 막아요. 중간에 나가면 요청이 끝난 뒤
  /// 로그인·온보딩으로 옮겨주지 못해서, 토큰이 지워진 채 홈에 남게 돼요.
  void _goBack() {
    if (_busy) {
      showAppNotice(context, '요청을 처리하고 있어요. 잠시만 기다려 주세요.');
      return;
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.room);
    }
  }

  Future<void> _logout() async {
    final confirmed = await showSettingsConfirmDialog(
      context,
      title: '로그아웃할까요?',
      confirmText: '로그아웃',
    );
    if (!confirmed || !mounted) return;

    setState(() => _busy = true);
    try {
      await _service.logout();
    } on SettingsException catch (e) {
      // 서버 요청은 실패해도 기기에서는 로그아웃됐어요.
      if (mounted) showAppNotice(context, e.message);
    } catch (_) {
      // 기기 저장소에서 토큰을 지우지 못했어요. 로그인이 남아 있을 수 있으니
      // 로딩을 끝내고 설정 화면에 남아서 다시 시도할 수 있게 해요.
      if (!mounted) return;
      setState(() => _busy = false);
      showAppNotice(context, '로그아웃하지 못했어요. 다시 시도해 주세요.');
      return;
    }
    if (mounted) context.go(AppRoutes.login);
  }

  Future<void> _withdraw(SettingsAccount account) async {
    final confirmed = await showSettingsConfirmDialog(
      context,
      title: '정말 탈퇴할까요?',
      message: '기록과 방이 모두 삭제되고\n되돌릴 수 없어요',
      confirmText: '탈퇴하기',
    );
    if (!confirmed || !mounted) return;

    // 자체 계정은 비밀번호로 본인 확인을 해요. (카카오·구글은 서비스가 다시 로그인시켜요)
    String? password;
    if (account.loginMethod == LoginMethod.local) {
      password = await showPasswordConfirmDialog(context);
      if (password == null || !mounted) return;
    }

    setState(() => _busy = true);
    try {
      final done = await _service.withdraw(account, password: password);
      if (!mounted) return;
      if (!done) {
        // 카카오·구글 로그인을 취소했어요. 탈퇴하지 않고 그대로 있어요.
        setState(() => _busy = false);
        return;
      }
      showAppNotice(context, '탈퇴했어요. 그동안 이용해 주셔서 감사해요.');
      context.go(AppRoutes.onboarding);
    } on SettingsException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppNotice(context, e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppNotice(context, const SettingsException().message);
    }
  }

  // ───────── 화면 ─────────

  @override
  Widget build(BuildContext context) {
    // 안드로이드 뒤로가기 버튼도 화면의 ← 버튼과 똑같이 동작하게 해요.
    return PopScope(
      canPop: !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        backgroundColor: SettingsStyle.background,
        body: SafeArea(
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: SettingsStyle.sidePadding,
                ),
                child: Column(
                  children: [
                    SettingsTopBar(title: '설정', onBack: _goBack),
                    Expanded(child: _buildBody()),
                  ],
                ),
              ),
              if (_busy)
                const Positioned.fill(
                  child: ColoredBox(
                    color: Colors.black12,
                    child: Center(
                      child: CircularProgressIndicator(
                        color: SettingsStyle.accent,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: SettingsStyle.accent),
      );
    }
    if (_loginRequired) {
      return MyPageMessage(
        text: '로그인하면 설정을 볼 수 있어요.',
        buttonText: '로그인하기',
        onPressed: () => context.go(AppRoutes.login),
      );
    }
    final account = _account;
    if (_errorMessage != null || account == null) {
      return MyPageMessage(
        text: _errorMessage ?? const SettingsException().message,
        buttonText: '다시 시도',
        onPressed: _load,
      );
    }

    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      children: [
        _ProfileCard(account: account, onTap: _openMyPage),
        const SettingsSectionLabel('앱 설정'),
        SettingsCard(
          children: [
            SettingsSwitchTile(
              title: '날씨 맞춤 배경',
              subtitle: switch (_weatherRegion) {
                final region? => weatherRegionLabel(region),
                null => '고른 지역의 날씨로 방 배경이 바뀌어요',
              },
              value: _weatherRegion != null,
              onChanged: _weatherSaving
                  ? null
                  : (on) => _toggleWeather(account, on),
            ),
            if (_aiPhoto case final aiPhoto?)
              SettingsSwitchTile(
                title: 'AI 사진 분석',
                subtitle: '기록 사진으로 카테고리·태그를 추천해요',
                value: aiPhoto,
                onChanged: _aiPhotoSaving ? null : _toggleAiPhoto,
              ),
          ],
        ),
        const SettingsSectionLabel('계정'),
        SettingsCard(children: _accountTiles(account)),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => _withdraw(account),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              foregroundColor: SettingsStyle.grayText,
            ),
            child: const Text('회원 탈퇴', style: SettingsStyle.withdraw),
          ),
        ),
        const SettingsSectionLabel('정보'),
        SettingsCard(
          children: [
            SettingsTile(
              title: '이용약관',
              onTap: () => context.push(AppRoutes.settingsTerms),
            ),
            SettingsTile(
              title: '개인정보 처리방침',
              onTap: () => context.push(AppRoutes.settingsPrivacy),
            ),
            SettingsTile(title: '앱 버전', value: _version ?? ''),
          ],
        ),
      ],
    );
  }

  List<Widget> _accountTiles(SettingsAccount account) {
    if (account.isGuest) {
      return [
        SettingsTile(
          title: '회원가입하기',
          subtitle: '가입하면 기록을 그대로 옮길 수 있어요',
          // TODO(guest): 비회원 → 회원 가입 전환 (POST /auth/guest/convert/local·kakao)
          //   이미 가입된 카카오 계정이면 합칠 수 없다는 오류 안내 필요
          onTap: () => showAppNotice(context, '비회원 가입 전환은 준비 중이에요.'),
        ),
      ];
    }
    return [
      // 계정 정보는 보기 전용이에요. 상세 화면 시안이 없어서 누르는 동작은 없어요.
      // TODO(api): 자체 로그인이면 '자체 로그인 · 이메일' (서버가 이메일을 주면)
      SettingsTile(title: '계정 정보', subtitle: account.loginMethod?.label),
      if (account.canChangePassword)
        SettingsTile(
          title: '비밀번호 변경',
          onTap: () => context.push(AppRoutes.settingsPassword),
        ),
      if (account.canLogout)
        SettingsTile(
          title: '로그아웃',
          titleColor: SettingsStyle.accent,
          showChevron: false,
          onTap: _logout,
        ),
    ];
  }
}

/// 맨 위 프로필 카드: 사진 + 닉네임. 누르면 마이페이지로 가요.
class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.account, required this.onTap});

  final SettingsAccount account;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SettingsCard(
      children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                // 사진이 없으면 기본 이미지
                ProfilePhoto(
                  size: 60,
                  imageUrl: account.profileImageUrl,
                  placeholder: const ColoredBox(
                    color: SettingsStyle.placeholder,
                    child: Icon(Icons.person, size: 36, color: AppColors.white),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    account.nickname,
                    style: SettingsStyle.nickname,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  size: 26,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
