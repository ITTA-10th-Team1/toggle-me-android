import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../data/models/my_page_data.dart';
import '../data/my_page_service.dart';
import 'widgets/hashtag_cloud.dart';
import 'widgets/my_page_style.dart';
import 'widgets/my_page_top_bar.dart';

/// 내 취향 해시태그 (전체보기): 마이페이지의 '전체보기'를 누르면 들어와요.
///
/// 마이페이지에서 이미 불러온 [tags]를 넘겨받아요.
/// 넘겨받지 못한 경우(주소로 바로 들어온 경우)에는 직접 불러와요.
class HashtagCloudScreen extends StatefulWidget {
  const HashtagCloudScreen({super.key, this.tags, this.service});

  final List<TagCount>? tags;
  final MyPageService? service;

  @override
  State<HashtagCloudScreen> createState() => _HashtagCloudScreenState();
}

class _HashtagCloudScreenState extends State<HashtagCloudScreen> {
  late List<TagCount>? _tags = widget.tags;
  late bool _isLoading = widget.tags == null;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.tags == null) _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final data = await (widget.service ?? ApiMyPageService()).load();
      if (!mounted) return;
      setState(() => _tags = data.tags);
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

  void _goBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.mypage);
    }
  }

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
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MyPageTopBar(title: '내 취향 해시태그', onBack: _goBack),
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
    final tags = _tags;
    if (tags == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _errorMessage ?? const MyPageException().message,
              style: MyPageStyle.message,
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _load,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
                side: const BorderSide(color: AppColors.textPrimary),
                shape: const StadiumBorder(),
              ),
              child: const Text('다시 시도'),
            ),
          ],
        ),
      );
    }
    if (tags.isEmpty) {
      return const Center(
        child: Text('아직 기록한 해시태그가 없어요.', style: MyPageStyle.message),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Text(
          '총 ${tags.length}개',
          style: const TextStyle(fontSize: 15, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 2),
        const Text(
          '자주 쓴 태그일수록 크고 진하게 보여요',
          style: TextStyle(fontSize: 13, color: MyPageStyle.grayText),
        ),
        const SizedBox(height: 16),
        Expanded(child: HashtagCloud(tags: tags)),
        const SizedBox(height: 16),
      ],
    );
  }
}
