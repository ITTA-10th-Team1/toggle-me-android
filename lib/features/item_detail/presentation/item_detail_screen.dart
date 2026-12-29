import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/widgets/app_notice.dart';
import '../../../core/widgets/room_navigation.dart';
import '../../guide/presentation/tutorial_coach.dart';
import '../../guide/presentation/tutorial_run.dart';
import '../data/item_detail_model.dart';
import 'providers/item_detail_provider.dart';
import '../../item/presentation/item_report_bottom_sheet.dart';
import '../../item/model/item_extra_link.dart';
import '../../../core/widgets/app_confirm_dialog.dart';

class ItemDetailScreen extends ConsumerStatefulWidget {
  const ItemDetailScreen({super.key, required this.itemId, this.tutorial});
  final TutorialRun? tutorial;

  final int itemId;

  @override
  ConsumerState<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends ConsumerState<ItemDetailScreen> {
  bool _isExtraLinksExpanded = false;
  final _recommendation = GlobalKey();

  void _leaveTutorial({bool skip = false}) {
    final run = widget.tutorial!;
    run.finished = !skip;
    run.skipped = skip;
    popOrGoRoom(context);
  }

  bool get _mirror => widget.tutorial?.furnitureCode == 'mirror';
  bool get _fridge => widget.tutorial?.furnitureCode == 'fridge';
  bool get _hasRecommendations => _mirror || _fridge;

  void _expandTutorialRecord() {
    if (_isRecommendationExpanded) return;

    final detailState = ref.read(itemDetailProvider);

    if (!detailState.isAiConsentLoaded) return;

    setState(() => _isRecommendationExpanded = true);

    if (_fridge && detailState.aiPhotoConsented) {
      ref.read(itemDetailProvider.notifier).fetchRecommendations(widget.itemId);
    }
  }

  CoachStep? _coach(ItemDetailState state) {
    final item = state.item;

    if (widget.tutorial == null || item == null || !state.isAiConsentLoaded) {
      return null;
    }

    final showAiRecommendations = state.aiPhotoConsented && _hasRecommendations;

    if (!showAiRecommendations) {
      if (!_isRecommendationExpanded) {
        return CoachStep(
          10,
          _recommendation,
          '방금 남긴 기록을 눌러 펼쳐볼까요?',
          above: true,
          onNext: _expandTutorialRecord,
        );
      }
      return CoachStep(
        11,
        _recommendation,
        state.aiPhotoConsented
            ? '사진과 메모, 선택한 태그를\n여기서 다시 볼 수 있어요.'
            : '사진과 메모를\n여기서 다시 볼 수 있어요.',
        above: true,
        action: '완료',
        onNext: _leaveTutorial,
      );
    }
    if (!_isRecommendationExpanded) {
      return CoachStep(
        10,
        _recommendation,
        '추천 아이템 목록을 눌러 펼쳐볼까요?\nAI가 비슷한 아이템들을 찾았어요.',
        above: true,
        onNext: _expandTutorialRecord,
      );
    }
    final empty = _mirror
        ? state.searchQueries.isEmpty
        : state.recommendations.isEmpty;
    return CoachStep(
      11,
      _recommendation,
      state.isLoadingRecommendations
          ? '추천을 불러오고 있어요.'
          : empty
          ? '추천이 없을 때도 기록을 다시 볼 수 있어요.'
          : '추천 아이템도 마음에 쏙 들었나요?\n내 취향을 점점 넓혀가봐요!',
      above: true,
      action: '완료',
      onNext: _leaveTutorial,
    );
  }

  bool _isRecommendationExpanded = false;
  bool _isEditingMemo = false;

  final TextEditingController _memoController = TextEditingController();
  String? _lastLoadedMemo;
  bool _allowPop = false;

  bool get _hasUnsavedMemo => _memoController.text != (_lastLoadedMemo ?? '');

  @override
  void dispose() {
    _memoController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(itemDetailProvider.notifier).fetchDetail(widget.itemId),
    );
  }

  Future<void> _deleteItem() async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.background,
        title: const Text('아이템을 삭제할까요?'),
        content: const Text('삭제한 아이템은 다시 복구할 수 없어요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              '취소',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              '삭제하기',
              style: TextStyle(color: AppColors.primary),
            ),
          ),
        ],
      ),
    );

    if (shouldDelete != true || !mounted) return;

    final success = await ref
        .read(itemDetailProvider.notifier)
        .deleteItem(widget.itemId);

    if (!mounted) return;

    if (success) {
      popOrGoRoom(context, true);
    } else {
      final message = ref.read(itemDetailProvider).errorMessage ?? '삭제에 실패했어요.';
      showAppNotice(context, message);
    }
  }

  Future<void> _handleExit() async {
    final state = ref.read(itemDetailProvider);

    if (state.isDeleting) return;

    if (state.isUpdatingMemo || state.isUpdatingVisibility) {
      showAppNotice(context, '작업이 완료된 후 이동해 주세요.');
      return;
    }

    if (!_hasUnsavedMemo) {
      popOrGoRoom(context);
      return;
    }

    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.background,
        title: const Text('저장하지 않은 메모가 있어요.'),
        content: const Text('변경한 메모를 저장하지 않고 나가시겠어요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              '취소',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              '나가기',
              style: TextStyle(color: AppColors.primary),
            ),
          ),
        ],
      ),
    );

    if (shouldExit != true || !mounted) return;

    setState(() {
      _allowPop = true;
    });

    await Future<void>.delayed(Duration.zero);

    if (mounted) {
      popOrGoRoom(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(itemDetailProvider);

    return PopScope(
      canPop:
          !state.isDeleting &&
          !state.isUpdatingMemo &&
          !state.isUpdatingVisibility &&
          (!_hasUnsavedMemo || _allowPop),
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleExit();
      },
      child: TutorialCoach(
        step: _coach(state),
        onExit: () => _leaveTutorial(skip: true),
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: Column(
              children: [
                _buildHeader(state.isDeleting),
                Expanded(child: _buildBody(state)),
                if (state.item != null &&
                    (widget.tutorial == null || state.isAiConsentLoaded))
                  Container(
                    color: AppColors.background,
                    child: _buildBottomButtons(state.isDeleting),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isDeleting) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
      child: Row(
        children: [
          const Spacer(),
          Material(
            color: AppColors.darkIvory,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: isDeleting ? null : _handleExit,
              child: SizedBox(
                width: 32,
                height: 32,
                child: Center(
                  child: SvgPicture.asset(
                    'assets/images/img_common_cancel.svg',
                    width: 18,
                    height: 18,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(ItemDetailState state) {
    if (state.isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (state.item == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '아이템을 불러오지 못했어요.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => ref
                  .read(itemDetailProvider.notifier)
                  .fetchDetail(widget.itemId),
              child: const Text('다시 시도'),
            ),
          ],
        ),
      );
    }

    final item = state.item!;

    final showAiRecommendations = state.aiPhotoConsented && _hasRecommendations;

    if (widget.tutorial != null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: AspectRatio(
                aspectRatio: 3 / 4,
                child: widget.tutorial!.photo == null
                    ? _buildItemImage(item.imageUrl, null)
                    : Image.memory(
                        widget.tutorial!.photo!,
                        fit: BoxFit.cover,
                        cacheWidth: 900,
                      ),
              ),
            ),
            const SizedBox(height: 12),
            KeyedSubtree(
              key: showAiRecommendations ? null : _recommendation,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!showAiRecommendations)
                    InkWell(
                      onTap: state.isAiConsentLoaded
                          ? () => setState(
                              () => _isRecommendationExpanded =
                                  !_isRecommendationExpanded,
                            )
                          : null,
                      child: _guidedHeader(null),
                    ),
                  if (showAiRecommendations || _isRecommendationExpanded) ...[
                    const Text('메모', style: AppTextStyles.head3),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        item.memo?.trim().isNotEmpty == true
                            ? item.memo!
                            : '작성한 메모가 없어요.',
                        style: AppTextStyles.body2,
                      ),
                    ),
                    if (state.aiPhotoConsented && item.tags.isNotEmpty)
                      Text(
                        item.tags
                            .map((tag) => tag.startsWith('#') ? tag : '#$tag')
                            .join('  '),
                        style: AppTextStyles.body2,
                      ),
                  ],
                ],
              ),
            ),
            if (showAiRecommendations) ...[
              const SizedBox(height: 24),
              SizeChangedLayoutNotifier(
                child: KeyedSubtree(
                  key: _recommendation,
                  child: _mirror
                      ? _buildMirrorSearchSection(state.searchQueries)
                      : _buildFoodSection(item.id, state),
                ),
              ),
            ],
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 10, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildItemImage(item.imageUrl, item.linkUrl),
          const SizedBox(height: 18),

          if (item.furnitureTypeId == 5) ...[
            _buildExtraLinksSection(item.extraLinks),
            const SizedBox(height: 18),
          ],

          if (item.linkUrl != null && item.linkUrl!.trim().isNotEmpty) ...[
            _buildLinkSection(item.linkTitle, item.linkUrl!),
            const SizedBox(height: 18),
          ],

          // AI 분석 동의 시에만 관련 아이템 추천 표시
          if (state.aiPhotoConsented) ...[
            _buildRecommendationSection(item.furnitureTypeId, item.id, state),
            const SizedBox(height: 18),
          ],

          _buildMemoSection(item.memo),
          const SizedBox(height: 18),

          // AI 분석 동의 상태에 따른 태그 및 안내 문구
          if (state.aiPhotoConsented)
            _buildTagSection(item.tags)
          else if (state.isAiConsentLoaded)
            _buildAiConsentNotice(),
        ],
      ),
    );
  }

  Future<void> _openExtraLink(String url) async {
    final uri = Uri.tryParse(url.trim());

    if (uri == null) {
      showAppNotice(context, '올바른 링크가 아니에요.');
      return;
    }

    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched && mounted) {
        showAppNotice(context, '링크를 열 수 없어요.');
      }
    } catch (e) {
      debugPrint('추가 링크 열기 실패: $e');

      if (mounted) {
        showAppNotice(context, '링크를 열 수 없어요.');
      }
    }
  }

  Future<void> _removeExtraLink(int index) async {
    final currentItem = ref.read(itemDetailProvider).item;
    if (currentItem == null) return;

    final confirmed = await AppConfirmDialog.show(
      context,
      title: '링크를 삭제할까요?',
      message: '삭제한 링크는 복구할 수 없어요.',
      cancelText: '취소',
      confirmText: '삭제',
    );

    if (!mounted || confirmed != true) return;

    final updatedLinks = [...currentItem.extraLinks];

    if (index < 0 || index >= updatedLinks.length) return;

    updatedLinks.removeAt(index);

    final success = await ref
        .read(itemDetailProvider.notifier)
        .updateExtraLinks(widget.itemId, updatedLinks);

    if (!mounted) return;

    if (success) {
      showAppNotice(context, '링크가 삭제되었습니다.');
    } else {
      final message =
          ref.read(itemDetailProvider).errorMessage ?? '링크 삭제에 실패했어요.';
      showAppNotice(context, message);
    }
  }

  Widget _buildExtraLinkInput({
    required TextEditingController controller,
    required String hint,
    required int maxLength,
    required TextInputType keyboardType,
    required bool enabled,
  }) {
    return TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      maxLength: maxLength,
      style: const TextStyle(
        fontFamily: 'Pretendard',
        fontSize: 13,
        color: AppColors.textPrimary,
      ),
      decoration: InputDecoration(
        counterText: '',
        hintText: hint,
        hintStyle: const TextStyle(
          fontFamily: 'Pretendard',
          fontSize: 12,
          color: AppColors.textSecondary,
        ),
        isDense: true,
        filled: true,
        fillColor: AppColors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.darkIvory),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.darkIvory),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.roomAccent),
        ),
      ),
    );
  }

  Widget _buildExtraLinksSection(List<ItemExtraLink> extraLinks) {
    final state = ref.watch(itemDetailProvider);
    final isBusy =
        state.isUpdatingExtraLinks ||
        state.isUpdatingMemo ||
        state.isUpdatingVisibility ||
        state.isDeleting;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              setState(() {
                _isExtraLinksExpanded = !_isExtraLinksExpanded;
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        style: const TextStyle(
                          fontFamily: 'Pretendard',
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary,
                        ),
                        children: [
                          const TextSpan(text: '추가 링크 '),
                          TextSpan(
                            text: '${extraLinks.length}',
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: isBusy ? null : _showAddExtraLinkSheet,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.darkIvory,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        '+ 추가',
                        style: TextStyle(
                          fontFamily: 'Pretendard',
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF4B4540),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    _isExtraLinksExpanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 22,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),

        if (_isExtraLinksExpanded) ...[
          const SizedBox(height: 10),

          if (extraLinks.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: Text(
                  '추가된 링크가 없어요.',
                  style: TextStyle(
                    fontFamily: 'Pretendard',
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            )
          else
            ...List.generate(extraLinks.length, (index) {
              final link = extraLinks[index];

              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SvgPicture.asset(
                        'assets/images/img_detail_plus_link.svg',
                        width: 36,
                        height: 36,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            GestureDetector(
                              onTap: () => _openExtraLink(link.url),
                              child: Text(
                                link.url,
                                style: const TextStyle(
                                  fontFamily: 'Pretendard',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            if (link.memo != null &&
                                link.memo!.trim().isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                link.memo!,
                                style: const TextStyle(
                                  fontFamily: 'Pretendard',
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 5),
                      GestureDetector(
                        onTap: isBusy ? null : () => _removeExtraLink(index),
                        child: SvgPicture.asset(
                          'assets/images/img_upload_delete_link.svg',
                          width: 25,
                          height: 25,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ],
    );
  }

  Widget _buildItemImage(String imageUrl, String? linkUrl) {
    final image = ClipRRect(
      borderRadius: BorderRadius.circular(15),
      child: AspectRatio(
        aspectRatio: 326.6279296875 / 435.50390625,
        child: imageUrl.isEmpty
            ? _imagePlaceholder()
            : Image.network(
                imageUrl,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _imagePlaceholder(),
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return _imagePlaceholder(
                    child: const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    ),
                  );
                },
              ),
      ),
    );

    if (linkUrl == null || linkUrl.trim().isEmpty) {
      return image;
    }

    return InkWell(
      onTap: () async {
        var uri = Uri.tryParse(linkUrl.trim());

        if (uri == null) return;

        if (!uri.hasScheme) {
          uri = Uri.tryParse('https://${linkUrl.trim()}');
        }

        if (uri == null) return;

        try {
          final launched = await launchUrl(
            uri,
            mode: LaunchMode.externalApplication,
          );

          if (!launched && mounted) {
            showAppNotice(context, '링크를 열 수 없어요.');
          }
        } catch (e) {
          debugPrint('링크 열기 실패: $e');
          if (mounted) {
            showAppNotice(context, '링크를 열 수 없어요.');
          }
        }
      },
      child: image,
    );
  }

  Widget _imagePlaceholder({Widget? child}) {
    return Container(
      color: const Color(0xFFD9D9D9),
      child:
          child ??
          const Center(
            child: Icon(
              Icons.image_not_supported_outlined,
              color: AppColors.textHint,
              size: 32,
            ),
          ),
    );
  }

  Widget _buildMemoSection(String? memo) {
    // 서버에서 메모가 새로 로드되거나 수정된 경우에만 입력값 갱신
    if (_lastLoadedMemo != memo) {
      _memoController.text = memo ?? '';
      _lastLoadedMemo = memo;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _sectionTitle('메모')),
            GestureDetector(
              onTap: () async {
                if (_isEditingMemo) {
                  final success = await _saveMemo();

                  if (success && mounted) {
                    setState(() {
                      _isEditingMemo = false;
                    });
                  }
                } else {
                  setState(() {
                    _isEditingMemo = true;
                  });
                }
              },
              child: Container(
                width: 61,
                height: 22,
                decoration: BoxDecoration(
                  color: _isEditingMemo
                      ? AppColors.roomAccent
                      : AppColors.darkIvory,
                  borderRadius: BorderRadius.circular(57),
                ),
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!_isEditingMemo) ...[
                        SvgPicture.asset(
                          'assets/images/img_detail_memo_edit.svg',
                          width: 12,
                          height: 12,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        _isEditingMemo ? '완료' : '수정',
                        style: const TextStyle(
                          fontFamily: 'Pretendard',
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.black,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _memoController,
          enabled:
              _isEditingMemo &&
              !ref.watch(itemDetailProvider).isUpdatingMemo &&
              !ref.watch(itemDetailProvider).isUpdatingVisibility &&
              !ref.watch(itemDetailProvider).isDeleting,
          maxLines: 1,
          maxLength: 200,
          style: const TextStyle(
            fontFamily: 'Pretendard',
            fontSize: 16,
            fontWeight: FontWeight.w400,
            letterSpacing: -0.4,
            color: AppColors.black,
          ),
          decoration: InputDecoration(
            counterText: '',
            hintText: '오늘 발견한 취향에 대해 자유롭게 적어보세요',
            hintStyle: const TextStyle(
              fontFamily: 'Pretendard',
              fontSize: 16,
              fontWeight: FontWeight.w400,
              letterSpacing: -0.4,
              color: AppColors.textSecondary,
            ),
            filled: true,
            fillColor: AppColors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 15,
              vertical: 17,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: _isEditingMemo
                    ? AppColors.roomAccent
                    : AppColors.darkIvory,
                width: _isEditingMemo ? 1.5 : 1,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: _isEditingMemo
                    ? AppColors.roomAccent
                    : AppColors.darkIvory,
                width: _isEditingMemo ? 1.5 : 1,
              ),
            ),
            focusedBorder: const OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(14)),
              borderSide: BorderSide(color: AppColors.roomAccent, width: 1.5),
            ),
            disabledBorder: const OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(14)),
              borderSide: BorderSide(color: AppColors.darkIvory, width: 1),
            ),
          ),
          onChanged: (_) => setState(() {}),
        ),
        if (_isEditingMemo)
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(top: 5, right: 4),
              child: Text(
                '${_memoController.text.length}/200',
                style: const TextStyle(
                  fontFamily: 'Pretendard',
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildLinkSection(String? linkTitle, String linkUrl) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _sectionTitle('링크'),
            const SizedBox(width: 6),
            const Text(
              '(사진 누르면 링크로 이동해요.)',
              style: TextStyle(
                fontFamily: 'Pretendard',
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 42),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            linkUrl,
            style: const TextStyle(
              fontSize: 12,
              height: 1.4,
              color: Color(0xFF545454),
            ),
          ),
        ),
      ],
    );
  }

  Future<bool> _saveMemo() async {
    if (!_hasUnsavedMemo) return true;

    final success = await ref
        .read(itemDetailProvider.notifier)
        .updateMemo(widget.itemId, _memoController.text);

    if (!mounted) return false;

    if (success) {
      final savedMemo = ref.read(itemDetailProvider).item?.memo ?? '';

      _memoController.text = savedMemo;
      _lastLoadedMemo = savedMemo;

      showAppNotice(context, '메모가 수정되었어요.');
    } else {
      showAppNotice(context, '메모 수정에 실패했어요. 다시 시도해 주세요.');
    }

    setState(() {});
    return success;
  }

  Widget _buildAiConsentNotice() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Center(
        child: Text(
          '설정에서 AI 분석을 켜서 다양한 기능을 활용해보세요.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'Pretendard',
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildTagSection(List<String> tags) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: tags.isEmpty
              ? [_tagChip('#', enabled: false)]
              : tags.map((tag) => _tagChip('#$tag')).toList(),
        ),
        const SizedBox(height: 14),
        GestureDetector(
          onTap: _showReportSheet,
          behavior: HitTestBehavior.opaque,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SvgPicture.asset(
                'assets/images/img_upload_flag.svg',
                width: 16,
                height: 16,
                fit: BoxFit.contain,
              ),
              const SizedBox(width: 5),
              Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'AI 추천·태그가 이상하다면 '),
                    TextSpan(
                      text: '신고하기',
                      style: const TextStyle(
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ],
                ),
                style: const TextStyle(
                  fontFamily: 'Pretendard',
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _showReportSheet() async {
    final detailState = ref.read(itemDetailProvider);
    final item = detailState.item;

    if (!detailState.aiPhotoConsented || item?.analysisId == null) {
      return;
    }

    // 중복 신고 방지
    if (detailState.isReporting || detailState.hasReported) {
      return;
    }

    final result = await showModalBottomSheet<ItemReportSelection>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const ItemReportBottomSheet(),
    );

    if (!mounted || result == null) return;

    // 신고 API 호출
    final success = await ref
        .read(itemDetailProvider.notifier)
        .reportAnalysis(targets: result.targets, reason: result.reason);

    if (!mounted) return;

    if (success) {
      showAppNotice(context, '신고가 접수되었습니다.');
    } else {
      final message =
          ref.read(itemDetailProvider).errorMessage ?? '신고에 실패했어요. 다시 시도해 주세요.';

      showAppNotice(context, message);
    }
  }

  Future<void> _showAddExtraLinkSheet() async {
    final result = await showModalBottomSheet<ItemExtraLink>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _AddExtraLinkSheet(),
    );

    if (!mounted || result == null) return;

    final currentItem = ref.read(itemDetailProvider).item;
    if (currentItem == null) return;

    if (currentItem.extraLinks.length >= 10) {
      showAppNotice(context, '추가 링크는 최대 10개까지 등록할 수 있어요.');
      return;
    }

    final updatedLinks = [...currentItem.extraLinks, result];

    final success = await ref
        .read(itemDetailProvider.notifier)
        .updateExtraLinks(widget.itemId, updatedLinks);

    if (!mounted) return;

    if (success) {
      showAppNotice(context, '링크가 추가되었습니다.');
    } else {
      final message =
          ref.read(itemDetailProvider).errorMessage ?? '링크 추가에 실패했어요.';
      showAppNotice(context, message);
    }
  }

  Widget _tagChip(String label, {bool enabled = true}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.darkIvory,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Pretendard',
          fontSize: 16,
          fontWeight: FontWeight.w400,
          height: 20 / 16,
          letterSpacing: -0.4,
          color: enabled ? const Color(0xFF4B4540) : AppColors.textHint,
        ),
      ),
    );
  }

  /// 네이버 쇼핑 검색 페이지 열기
  Future<void> _openShoppingSearch(String query) async {
    final uri = Uri.https('search.shopping.naver.com', 'search/all', {
      'query': query,
    });

    final success = await launchUrl(uri, mode: LaunchMode.externalApplication);

    if (!success && mounted) {
      showAppNotice(context, '쇼핑 검색 페이지를 열지 못했어요.');
    }
  }

  Widget _guidedHeader(int? count) => Container(
    constraints: const BoxConstraints(minHeight: 79),
    decoration: BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: AppColors.darkIvory),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    child: Row(
      children: [
        if (count != null)
          Container(
            width: 46,
            height: 46,
            padding: const EdgeInsets.all(11),
            decoration: const BoxDecoration(
              color: Color(0xffffe7d9),
              shape: BoxShape.circle,
            ),
            child: SvgPicture.asset('assets/guide/sparkles.svg'),
          )
        else
          const Icon(Icons.notes_rounded, size: 36),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                count == null ? '기록 자세히 보기' : '이것도 좋아하실 것 같아요!',
                style: AppTextStyles.head3,
              ),
              Text(
                count == null
                    ? '저장한 메모와 태그'
                    : count == 0
                    ? '이 기록과 비슷한 아이템'
                    : '이 기록과 비슷한 아이템 $count개',
                style: AppTextStyles.body2.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        RotatedBox(
          quarterTurns: _isRecommendationExpanded ? 2 : 0,
          child: SvgPicture.asset(
            'assets/guide/expand.svg',
            width: 30,
            height: 30,
          ),
        ),
      ],
    ),
  );

  /// 거울 AI 추천 검색어
  Widget _buildMirrorSearchSection(
    List<String> searchQueries, {
    bool showHeader = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeader)
          InkWell(
            onTap: () {
              setState(() {
                _isRecommendationExpanded = !_isRecommendationExpanded;
              });
            },
            child: widget.tutorial != null
                ? _guidedHeader(searchQueries.length)
                : Row(
                    children: [
                      const Text(
                        'AI 추천 상품',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        _isRecommendationExpanded
                            ? Icons.keyboard_arrow_up
                            : Icons.keyboard_arrow_down,
                        size: 20,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
          ),
        if (_isRecommendationExpanded) ...[
          const SizedBox(height: 10),
          if (searchQueries.isEmpty)
            const Text(
              '추천 검색어가 없어요.',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: searchQueries.map((query) {
                return InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _openShoppingSearch(query),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.darkIvory,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          query,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 5),
                        const Icon(
                          Icons.open_in_new,
                          size: 14,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ],
    );
  }

  Widget _buildRecommendationSection(
    int furnitureTypeId,
    int itemId,
    ItemDetailState state,
  ) {
    final nickname = ref.watch(currentMemberNicknameProvider).value ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 모든 가구에서 공통으로 사용하는 AI 추천 헤더
        Material(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              final shouldExpand = !_isRecommendationExpanded;

              setState(() {
                _isRecommendationExpanded = shouldExpand;
              });

              // 냉장고와 책장만 기존 추천 API 호출
              if (shouldExpand && [1, 2, 3, 5, 6].contains(furnitureTypeId)) {
                ref
                    .read(itemDetailProvider.notifier)
                    .fetchRecommendations(itemId);
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  // AI 아이콘
                  Container(
                    width: 48,
                    height: 48,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFFE9DD),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Transform.scale(
                        scale: 1.5,
                        child: SvgPicture.asset(
                          'assets/images/img_detail_AI.svg',
                          width: 32,
                          height: 32,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // 제목 및 설명
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nickname.isEmpty
                              ? '이것도 좋아하실 것 같아요!'
                              : '$nickname님, 이것도 좋아하실 것 같아요!',
                          style: const TextStyle(
                            fontFamily: 'Pretendard',
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'AI가 취향에 맞는 아이템을 추천해 드려요.',
                          style: TextStyle(
                            fontFamily: 'Pretendard',
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 펼치기 / 접기
                  Icon(
                    _isRecommendationExpanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 22,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),

        // 가구별 추천 콘텐츠
        if (_isRecommendationExpanded) ...[
          const SizedBox(height: 12),

          if (furnitureTypeId == 1)
            _buildMirrorSearchSection(state.searchQueries, showHeader: false)
          else if (furnitureTypeId == 2)
            _buildFoodSection(itemId, state, showHeader: false)
          else if (furnitureTypeId == 3)
            _buildBookSection(itemId, state, showHeader: false)
          else if (furnitureTypeId == 5)
            _buildTvSection(state)
          else if (furnitureTypeId == 6)
            _buildVanitySection(state)
          else
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: Text('추천 기능을 지원하지 않는 가구예요.')),
            ),
        ],
      ],
    );
  }

  Widget _buildFoodSection(
    int itemId,
    ItemDetailState state, {
    bool showHeader = true,
  }) {
    const subtitle = '이 기록과 비슷한 아이템 3개';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeader)
          // AI 추천 헤더 카드
          Material(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                final shouldExpand = !_isRecommendationExpanded;

                setState(() {
                  _isRecommendationExpanded = shouldExpand;
                });

                if (shouldExpand) {
                  ref
                      .read(itemDetailProvider.notifier)
                      .fetchRecommendations(itemId);
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: widget.tutorial != null
                    ? _guidedHeader(state.recommendations.length)
                    : Row(
                        children: [
                          // AI 아이콘
                          Container(
                            width: 48,
                            height: 48,
                            decoration: const BoxDecoration(
                              color: Color(0xFFFFE9DD),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Transform.scale(
                                scale: 1.5,
                                child: SvgPicture.asset(
                                  'assets/images/img_detail_AI.svg',
                                  width: 32,
                                  height: 32,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),

                          // 제목 및 설명
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  '이것도 좋아하실 것 같아요!',
                                  style: TextStyle(
                                    fontFamily: 'Pretendard',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  subtitle,
                                  style: const TextStyle(
                                    fontFamily: 'Pretendard',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w400,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // 펼치기 / 접기
                          Icon(
                            _isRecommendationExpanded
                                ? Icons.keyboard_arrow_up
                                : Icons.keyboard_arrow_down,
                            size: 22,
                            color: AppColors.textSecondary,
                          ),
                        ],
                      ),
              ),
            ),
          ),

        // 추천 아이템 목록
        if (_isRecommendationExpanded) ...[
          const SizedBox(height: 12),

          if (state.isLoadingRecommendations)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            )
          else if (state.recommendationError != null)
            Center(
              child: Column(
                children: [
                  const Text(
                    '추천 아이템을 불러오지 못했어요.',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  TextButton(
                    onPressed: () => ref
                        .read(itemDetailProvider.notifier)
                        .fetchRecommendations(itemId),
                    child: const Text(
                      '다시 시도',
                      style: TextStyle(color: AppColors.primary),
                    ),
                  ),
                ],
              ),
            )
          else if (state.recommendations.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  '추천할 아이템이 없어요.',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            )
          else
            SizedBox(
              height: 180,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: state.recommendations.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  return _buildRecommendationCard(state.recommendations[index]);
                },
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildBookSection(
    int itemId,
    ItemDetailState state, {
    bool showHeader = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeader)
          InkWell(
            onTap: () {
              final shouldExpand = !_isRecommendationExpanded;

              setState(() {
                _isRecommendationExpanded = shouldExpand;
              });
            },
            child: Row(
              children: [
                const Text(
                  '이것도 좋아하실 것 같아요!',
                  style: TextStyle(
                    fontFamily: 'Pretendard',
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const Spacer(),
                Icon(
                  _isRecommendationExpanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  size: 22,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        if (_isRecommendationExpanded) ...[
          const SizedBox(height: 12),

          if (state.isLoadingRecommendations)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            )
          else if (state.recommendationError != null)
            Center(
              child: Column(
                children: [
                  const Text('책 추천을 불러오지 못했어요.'),
                  TextButton(
                    onPressed: () => ref
                        .read(itemDetailProvider.notifier)
                        .fetchRecommendations(itemId),
                    child: const Text('다시 시도'),
                  ),
                ],
              ),
            )
          else if (state.bookRecommendations.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  '추천할 책이 없어요.',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            )
          else
            SizedBox(
              height: 205,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: state.bookRecommendations.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final book = state.bookRecommendations[index];

                  return GestureDetector(
                    onTap: book.url == null || book.url!.isEmpty
                        ? null
                        : () async {
                            final uri = Uri.tryParse(book.url!);
                            if (uri == null) return;

                            await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                          },
                    child: SizedBox(
                      width: 108,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(15),
                              child: Image.network(
                                book.thumbnail,
                                width: 108,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => _imagePlaceholder(),
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            book.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            book.authors.join(', '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildRecommendationCard(ItemRecommendationModel item) {
    return SizedBox(
      width: 108,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 108.66 / 144.876,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: item.imageUrl.isEmpty
                  ? _imagePlaceholder()
                  : Image.network(
                      item.imageUrl,
                      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _imagePlaceholder(),
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;
                        return _imagePlaceholder(
                          child: const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            item.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  /// TV AI 추천 콘텐츠
  Widget _buildTvSection(ItemDetailState state) {
    if (state.isLoadingRecommendations) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    if (state.recommendationError != null) {
      return const Center(
        child: Text(
          'TV 추천을 불러오지 못했어요.',
          style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      );
    }

    if (state.tvRecommendations.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: Text(
            '추천할 영상이 없어요.',
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
        ),
      );
    }

    return SizedBox(
      height: 180,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: state.tvRecommendations.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final video = state.tvRecommendations[index];

          return SizedBox(
            width: 140,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: video.imageUrl == null || video.imageUrl!.isEmpty
                        ? _imagePlaceholder()
                        : Image.network(
                            video.imageUrl!,
                            width: 140,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => _imagePlaceholder(),
                          ),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  video.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// 화장대 AI 추천 콘텐츠
  Widget _buildVanitySection(ItemDetailState state) {
    if (state.isLoadingRecommendations) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    if (state.recommendationError != null) {
      return const Center(
        child: Text(
          '상품 추천을 불러오지 못했어요.',
          style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      );
    }

    if (state.vanityRecommendations.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: Text(
            '추천할 상품이 없어요.',
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
        ),
      );
    }

    return SizedBox(
      height: 180,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: state.vanityRecommendations.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final product = state.vanityRecommendations[index];

          return SizedBox(
            width: 108,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: product.imageUrl == null || product.imageUrl!.isEmpty
                        ? _imagePlaceholder()
                        : Image.network(
                            product.imageUrl!,
                            width: 108,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => _imagePlaceholder(),
                          ),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildBottomButtons(bool isDeleting) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 10, 12),
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: OutlinedButton(
          onPressed: isDeleting ? null : _deleteItem,
          style: OutlinedButton.styleFrom(
            backgroundColor: AppColors.buttonSecondary,
            foregroundColor: AppColors.textSecondary,
            side: const BorderSide(color: AppColors.border, width: 1),
            shape: const StadiumBorder(),
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          ),
          child: isDeleting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text(
                  '삭제하기',
                  style: TextStyle(
                    fontFamily: 'Pretendard',
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                  ),
                ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontFamily: 'Pretendard',
        fontSize: 20,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.5,
        color: AppColors.textPrimary,
      ),
    );
  }
}

class _AddExtraLinkSheet extends StatefulWidget {
  const _AddExtraLinkSheet();

  @override
  State<_AddExtraLinkSheet> createState() => _AddExtraLinkSheetState();
}

class _AddExtraLinkSheetState extends State<_AddExtraLinkSheet> {
  final _urlController = TextEditingController();
  final _memoController = TextEditingController();

  @override
  void dispose() {
    _urlController.dispose();
    _memoController.dispose();
    super.dispose();
  }

  void _addLink() {
    final url = _urlController.text.trim();
    final memo = _memoController.text.trim();

    if (url.isEmpty) {
      showAppNotice(context, '링크를 입력해 주세요.');
      return;
    }

    if (url.length > 500 || memo.length > 200) {
      showAppNotice(context, '입력 가능한 글자 수를 확인해 주세요.');
      return;
    }

    Navigator.pop(
      context,
      ItemExtraLink(url: url, memo: memo.isEmpty ? null : memo),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        top: false,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          decoration: const BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 상단 손잡이
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9D9D9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 22),

              const Text(
                '링크 추가',
                style: TextStyle(
                  fontFamily: 'Pretendard',
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),

              const Text(
                '사진 없이 링크와 메모만 저장돼요.',
                style: TextStyle(
                  fontFamily: 'Pretendard',
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 20),

              _buildInput(
                controller: _urlController,
                hint: '유튜브 링크를 붙여넣어 주세요',
                maxLength: 500,
                keyboardType: TextInputType.url,
              ),
              const SizedBox(height: 10),

              _buildInput(
                controller: _memoController,
                hint: '이 링크에 대한 메모(선택)',
                maxLength: 200,
                keyboardType: TextInputType.text,
              ),
              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _addLink,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.black,
                    foregroundColor: AppColors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    '추가하기',
                    style: TextStyle(
                      fontFamily: 'Pretendard',
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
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

  Widget _buildInput({
    required TextEditingController controller,
    required String hint,
    required int maxLength,
    required TextInputType keyboardType,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      maxLength: maxLength,
      style: const TextStyle(
        fontFamily: 'Pretendard',
        fontSize: 13,
        color: AppColors.textPrimary,
      ),
      decoration: InputDecoration(
        counterText: '',
        hintText: hint,
        hintStyle: const TextStyle(
          fontFamily: 'Pretendard',
          fontSize: 12,
          color: AppColors.textSecondary,
        ),
        isDense: true,
        filled: true,
        fillColor: AppColors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.darkIvory),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.darkIvory),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.roomAccent),
        ),
      ),
    );
  }
}
