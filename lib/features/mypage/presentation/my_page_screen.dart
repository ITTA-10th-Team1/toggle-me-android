import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_notice.dart';
import '../../guide/presentation/tutorial_run.dart';
import '../data/models/my_page_data.dart';
import '../data/models/my_profile.dart';
import '../data/my_page_service.dart';
import 'widgets/my_page_message.dart';
import 'widgets/my_page_style.dart';
import 'widgets/my_page_top_bar.dart';
import 'widgets/profile_photo.dart';

/// 마이페이지: 메인 홈 왼쪽 위 프로필 아이콘을 누르면 들어와요.
/// service를 안 넣으면 실제 서버를 써요. 테스트에서는 가짜 서비스를 넣어요.
class MyPageScreen extends StatefulWidget {
  const MyPageScreen({super.key, this.service, this.fromSettings = false});

  final MyPageService? service;

  /// 설정의 프로필 카드로 들어왔으면 true.
  /// 시안대로 설정 버튼을 숨기고, 뒤로가기는 설정으로 돌아가요.
  final bool fromSettings;

  @override
  State<MyPageScreen> createState() => _MyPageScreenState();
}

class _MyPageScreenState extends State<MyPageScreen> {
  late final MyPageService _service = widget.service ?? ApiMyPageService();

  MyPageData? _data;
  bool _isLoading = true;
  bool _loginRequired = false; // 비회원이 들어온 경우
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _loginRequired = false;
    });
    try {
      final data = await _service.load();
      if (!mounted) return;
      setState(() => _data = data);
    } on MyPageLoginRequiredException {
      if (!mounted) return;
      setState(() => _loginRequired = true);
    } on MyPageException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorMessage = const MyPageException().message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ───────── 동작 ─────────

  /// 뒤로가기: 메인 홈으로. (홈에서 push로 들어오므로 보통은 pop)
  void _goBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.room);
    }
  }

  /// 프로필 편집으로 가요. 저장하고 돌아오면(true) 새 닉네임·사진을 다시 불러와요.
  Future<void> _openProfileEdit(MyPageData data) async {
    final saved = await context.push<bool>(
      AppRoutes.mypageProfile,
      extra: MyProfile(
        nickname: data.nickname,
        profileImageUrl: data.profileImageUrl,
      ),
    );
    if (saved == true && mounted) _load();
  }

  /// 설정으로 가요. 설정에서도 프로필을 바꿀 수 있어서, 돌아오면 새로 고쳐요.
  Future<void> _openSettings() async {
    await context.push(AppRoutes.settings);
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    try {
      final data = await _service.load();
      if (mounted) setState(() => _data = data);
    } catch (_) {
      // 새로 고치지 못해도 보고 있던 화면은 그대로 둬요.
    }
  }

  void _openAllTags(MyPageData data) {
    context.push(AppRoutes.mypageHashtags, extra: data.tags);
  }

  /// 가구 칸을 누르면 그 가구의 기록 모아보기로 이동해요.
  void _openCategory(FurnitureRecordCount category) {
    final id = category.furnitureTypeId;
    if (id == null) {
      showAppNotice(context, '${category.label} 기록은 준비 중이에요.');
      return;
    }
    context.push(
      Uri(
        path: AppRoutes.items,
        queryParameters: {'furnitureTypeId': '$id'},
      ).toString(),
    );
  }

  // ───────── 화면 ─────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MyPageStyle.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: MyPageStyle.sidePadding,
          ),
          child: Column(
            children: [
              MyPageTopBar(
                title: '마이페이지',
                onBack: _goBack,
                // 시안: 홈 → 설정 → 마이페이지라서 마이페이지에는 설정 버튼이 없어요.
                // TODO(router): 홈 프로필 버튼이 설정으로 바뀌면 이 버튼 지우기 (메인 방 담당과 협의)
                trailing: widget.fromSettings
                    ? null
                    : MyPageCircleButton(
                        tooltip: '설정',
                        icon: Icons.settings_outlined,
                        onPressed: _openSettings,
                      ),
              ),
              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.roomAccent),
      );
    }
    if (_loginRequired) {
      return MyPageMessage(
        text: '로그인하면 마이페이지를 볼 수 있어요.',
        buttonText: '로그인하기',
        onPressed: () => context.go(AppRoutes.login),
      );
    }
    final data = _data;
    if (_errorMessage != null || data == null) {
      return MyPageMessage(
        text: _errorMessage ?? const MyPageException().message,
        buttonText: '다시 시도',
        onPressed: _load,
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ProfileCard(
            nickname: data.nickname,
            profileImageUrl: data.profileImageUrl,
            onEdit: () => _openProfileEdit(data),
          ),
          const SizedBox(height: 24),
          _SectionHeader(
            title: '내 취향 해시태그',
            trailing: data.tags.isEmpty
                ? null
                : TextButton(
                    onPressed: () => _openAllTags(data),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      '전체보기 ›',
                      style: MyPageStyle.sectionAction,
                    ),
                  ),
          ),
          const SizedBox(height: 12),
          if (data.tags.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('아직 기록한 해시태그가 없어요.', style: MyPageStyle.message),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 10,
              children: [
                for (final tag in data.previewTags) _TagChip(name: tag.name),
              ],
            ),
          const SizedBox(height: 28),
          _SectionHeader(
            title: '내 기록',
            trailing: Text(
              '총 ${data.totalRecords}개',
              style: MyPageStyle.sectionAction,
            ),
          ),
          const SizedBox(height: 12),
          _CategoryGrid(categories: data.categories, onTap: _openCategory),
          const SizedBox(height: 24),
          _TutorialRow(
            onTap: () =>
                context.go(AppRoutes.room, extra: TutorialReplayRequest()),
          ),
        ],
      ),
    );
  }
}

/// 프로필 카드: 사진 + 닉네임 + 편집 버튼
class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.nickname,
    required this.profileImageUrl,
    required this.onEdit,
  });

  final String nickname;
  final String? profileImageUrl;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: MyPageStyle.card(),
      child: Row(
        children: [
          // 사진이 없으면 기본 이미지(회색 원)예요.
          ProfilePhoto(
            size: 70,
            imageUrl: profileImageUrl,
            placeholder: const ColoredBox(color: MyPageStyle.placeholder),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              nickname,
              style: MyPageStyle.nickname,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            // TODO(api): '토글미와 함께한 지 N일'은 서버가 가입일을 주면 닉네임 아래에 추가
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onEdit,
            style: TextButton.styleFrom(
              backgroundColor: MyPageStyle.circleButton,
              foregroundColor: AppColors.textPrimary,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('편집', style: TextStyle(fontSize: 14)),
          ),
        ],
      ),
    );
  }
}

/// 구역 제목 줄: 왼쪽 제목 + 오른쪽 작은 글자(전체보기, 총 N개)
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: MyPageStyle.sectionTitle)),
        ?trailing,
      ],
    );
  }
}

/// 마이페이지 첫 화면의 해시태그 (크기는 모두 같아요)
class _TagChip extends StatelessWidget {
  const _TagChip({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: MyPageStyle.chipBorder),
      ),
      child: Text('#$name', style: MyPageStyle.chip),
    );
  }
}

/// 가구별 기록 수: 한 줄에 3칸씩
class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({required this.categories, required this.onTap});

  final List<FurnitureRecordCount> categories;
  final ValueChanged<FurnitureRecordCount> onTap;

  static const _columns = 3;
  static const _gap = 10.0;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var start = 0; start < categories.length; start += _columns) {
      final end = (start + _columns).clamp(0, categories.length);
      if (rows.isNotEmpty) rows.add(const SizedBox(height: _gap));
      rows.add(
        Row(
          children: [
            for (var i = start; i < start + _columns; i++) ...[
              if (i > start) const SizedBox(width: _gap),
              Expanded(
                child: i < end
                    ? _CategoryTile(
                        category: categories[i],
                        onTap: () => onTap(categories[i]),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ],
        ),
      );
    }
    return Column(children: rows);
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category, required this.onTap});

  final FurnitureRecordCount category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${category.label} 기록 ${category.count}개',
      excludeSemantics: true,
      child: Material(
        color: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: MyPageStyle.cardBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('category_${category.label}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(
              children: [
                // TODO(design): 가구 아이콘 이미지를 받으면 회색 네모 대신 넣기
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: MyPageStyle.placeholder,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                const SizedBox(height: 10),
                Text(category.label, style: MyPageStyle.categoryLabel),
                const SizedBox(height: 6),
                Text('${category.count}', style: MyPageStyle.categoryCount),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// '튜토리얼 다시 보기' 줄
class _TutorialRow extends StatelessWidget {
  const _TutorialRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: MyPageStyle.cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 22, vertical: 20),
          child: Row(
            children: [
              Expanded(child: Text('튜토리얼 다시 보기', style: MyPageStyle.row)),
              Icon(Icons.chevron_right, color: MyPageStyle.grayText),
            ],
          ),
        ),
      ),
    );
  }
}
