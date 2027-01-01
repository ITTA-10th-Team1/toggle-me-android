import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';
import 'package:toggle_me/app/theme/app_colors.dart';
import 'package:toggle_me/core/widgets/app_confirm_dialog.dart';
import 'package:toggle_me/core/widgets/app_notice.dart';

import '../../../core/network/request_error_message.dart';
import '../../../core/widgets/room_navigation.dart';
import '../../guide/presentation/tutorial_coach.dart';
import '../../guide/presentation/tutorial_run.dart';
import '../data/item_image_picker.dart';
import 'item_report_bottom_sheet.dart';
import 'providers/item_upload_provider.dart';
import '../model/item_extra_link.dart';

class ItemUploadScreen extends ConsumerStatefulWidget {
  const ItemUploadScreen({
    super.key,
    this.floorNumber = 1,
    this.tutorial,
    this.picker,
  });
  final int floorNumber;
  final ItemImagePicker? picker;
  final TutorialRun? tutorial;

  @override
  ConsumerState<ItemUploadScreen> createState() => _ItemUploadScreenState();
}

class _ItemUploadScreenState extends ConsumerState<ItemUploadScreen> {
  late final _imagePicker = widget.picker ?? ItemImagePicker();
  final TextEditingController _memoController = TextEditingController();
  final TextEditingController _linkController = TextEditingController();

  final List<_ExtraLinkInput> _extraLinkInputs = [];

  void _addExtraLink() {
    if (_extraLinkInputs.length >= 10) {
      _showMessage('추가 링크는 최대 10개까지 등록할 수 있어요.');
      return;
    }

    setState(() {
      _extraLinkInputs.add(_ExtraLinkInput());
    });
  }

  void _removeExtraLink(int index) {
    if (index < 0 || index >= _extraLinkInputs.length) return;

    setState(() {
      final removed = _extraLinkInputs.removeAt(index);
      removed.dispose();
    });
  }

  final _photo = GlobalKey(),
      _row = GlobalKey(),
      _memo = GlobalKey(),
      _tags = GlobalKey(),
      _save = GlobalKey();
  final _horizontal = ScrollController();
  int _step = 2;
  int? _recommended;

  bool get guided => widget.tutorial != null;

  void _advance(int next) {
    FocusScope.of(context).unfocus();
    setState(() => _step = next);
    if (_horizontal.hasClients && (next == 4 || next == 5)) {
      final max = _horizontal.position.maxScrollExtent;
      _horizontal.jumpTo(
        next == 4 ? max : ((_selectedCategory ?? 0) * 98.0).clamp(0.0, max),
      );
    }
  }

  void _exit() {
    if (ref.read(itemUploadProvider).isSubmitting) return;
    widget.tutorial!.skipped = true;
    popOrGoRoom(context);
  }

  CoachStep? _coach(ItemUploadState state) {
    if (!guided) return null;
    final busy =
        state.isUploading || state.isCheckingConsent || state.isGeneratingTags;
    final count = state.selectedTags.length;
    final name = _recommended == null ? null : _categories[_recommended!].name;
    final particle = name == '책상' || name == '거울' ? '을' : '를';
    return switch (_step) {
      2 => CoachStep(
        2,
        _photo,
        busy ? '사진을 보고 어울리는 가구를 찾고 있어요.' : '먼저 사진을 올려요.\nAI가 어울리는 가구를 골라줄 거예요.',
        emphasis: '사진',
        busy: busy,
        blockTarget: busy,
      ),
      3 => CoachStep(
        3,
        _row,
        name == null
            ? '사진을 담을 가구를 직접 골라주세요.'
            : 'AI가 사진을 보고 ‘$name’$particle 골랐어요.\n다른 가구를 눌러 바꿔도 돼요!',
        action: '다음',
        onNext: _selectedFurnitureTypeId == null ? null : () => _advance(4),
      ),
      4 => CoachStep(
        4,
        _row,
        '어디에 담을지 애매한 취향은\n상자에 담으면 돼요.',
        emphasis: '상자',
        action: '다음',
        onNext: () => _advance(5),
        blockTarget: true,
      ),
      5 => CoachStep(
        5,
        _memo,
        'AI가 태그를 만드는 동안\n짧게 메모를 남겨볼까요?',
        emphasis: '메모',
        above: true,
        action: '다음',
        onNext: () => _advance(6),
      ),
      6 => CoachStep(
        6,
        _tags,
        busy
            ? '태그를 만드는 중이에요.'
            : state.recommendedTags.isEmpty
            ? '추천 태그가 없어요.\n사진만 기록할 수 있어요.'
            : '마음에 드는 태그를 모두 선택해주세요.\n여러 개 고를 수 있어요.',
        emphasis: '모두 선택',
        above: true,
        action: '다음',
        onNext: busy || (count == 0 && state.recommendedTags.isNotEmpty)
            ? null
            : () => _advance(7),
      ),
      7 => CoachStep(
        7,
        _save,
        '이제 ‘기록하기’를 눌러주세요!',
        emphasis: '‘기록하기’',
        above: true,
        onNext: state.isSubmitting || busy ? null : _handleSubmit,
        blockTarget: state.isSubmitting,
      ),
      _ => null,
    };
  }

  int? _selectedCategory;

  final List<_CategoryItem> _categories = const [
    _CategoryItem(
      '거울',
      code: 'mirror',
      imagePath: 'assets/images/img_upload_mirror.png',
    ),

    _CategoryItem(
      '냉장고',
      code: 'fridge',
      imagePath: 'assets/images/img_upload_refrigerator.png',
    ),
    _CategoryItem(
      '책상',
      code: 'desk',
      imagePath: 'assets/images/img_upload_desk.svg',
    ),
    _CategoryItem(
      '화장대',
      code: 'vanity',
      imagePath: 'assets/room/raster/img_room_edit_vanity.webp',
    ),
    _CategoryItem(
      'TV',
      code: 'tv',
      imagePath: 'assets/room/raster/img_room_edit_tv.webp',
    ),
    _CategoryItem(
      '상자',
      code: 'box',
      imagePath: 'assets/room/raster/img_room_edit_box.png',
    ),
  ];

  int? get _selectedFurnitureTypeId {
    final index = _selectedCategory;
    if (index == null) return null;
    return ref
        .read(recordingFurnitureProvider(widget.floorNumber))
        .asData
        ?.value[_categories[index].code];
  }

  @override
  void dispose() {
    _horizontal.dispose();
    _memoController.dispose();
    _linkController.dispose();
    for (final input in _extraLinkInputs) {
      input.dispose();
    }
    super.dispose();
  }

  Future<void> _showImagePicker() async {
    if (ref.read(itemUploadProvider).isSubmitting) return;

    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('갤러리에서 선택'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickImage(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('카메라로 촬영'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickImage(ImageSource.camera);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    if (ref.read(itemUploadProvider).isSubmitting) return;

    // 미리 선택한 카테고리가 있다면 해당 ID 사용
    final furnitureTypeId = _selectedFurnitureTypeId;

    try {
      final image = source == ImageSource.gallery
          ? await _imagePicker.pickFromGallery()
          : await _imagePicker.pickFromCamera();

      if (!mounted || image == null) return;

      // 일반 기록과 튜토리얼 모두 가구 목록 조회
      final available = await ref.read(
        recordingFurnitureProvider(widget.floorNumber).future,
      );
      if (!mounted) return;

      if (!_categories.any((c) => available.containsKey(c.code))) {
        _showMessage('먼저 방 편집에서 가구를 꺼내 주세요.');
        return;
      }

      await ref
          .read(itemUploadProvider.notifier)
          .setImage(
            image,
            furnitureTypeId: furnitureTypeId,
            skipAnalysis:
                _selectedCategory != null &&
                _categories[_selectedCategory!].code == 'box',
          );

      if (!mounted) return;

      final state = ref.read(itemUploadProvider);
      if (state.errorMessage != null) {
        _showMessage(state.errorMessage!);
      }

      final notifier = ref.read(itemUploadProvider.notifier);

      // 이미지 업로드에 실패했다면 이후 추천 처리 중단
      if (state.imageKey == null) {
        if (guided) notifier.removeImage();
        return;
      }

      if (guided) {
        // 기존 튜토리얼 추천 로직 유지
        final id = notifier.firstAvailable(
          available.entries
              .where((e) => _categories.any((c) => c.code == e.key))
              .map((e) => e.value),
        );

        if (id != null) {
          final index = _categories.indexWhere((c) => available[c.code] == id);

          if (index >= 0) {
            _recommended = _selectedCategory = index;

            unawaited(
              notifier.selectFurniture(
                id,
                skipAnalysis: _categories[index].code == 'box',
              ),
            );

            if (_horizontal.hasClients) {
              _horizontal.jumpTo(
                (index * 98.0).clamp(0.0, _horizontal.position.maxScrollExtent),
              );
            }
          }
        }

        _advance(3);
      } else if (furnitureTypeId == null) {
        // 일반 기록: 카테고리를 미리 선택하지 않았다면 AI 추천 결과 사용
        final id = notifier.firstAvailable(available.values);

        if (id != null) {
          final index = _categories.indexWhere((c) => available[c.code] == id);

          if (index >= 0) {
            setState(() {
              _selectedCategory = index;
            });

            await notifier.selectFurniture(
              id,
              skipAnalysis: _categories[index].code == 'box',
            );

            if (!mounted) return;

            if (_horizontal.hasClients) {
              _horizontal.jumpTo(
                (index * 98.0).clamp(0.0, _horizontal.position.maxScrollExtent),
              );
            }
          }
        } else {
          _showMessage('추천할 수 있는 가구가 없어요. 카테고리를 직접 선택해 주세요.');
        }
      }
    } catch (error) {
      if (mounted) {
        ref.invalidate(recordingFurnitureProvider(widget.floorNumber));
        _showMessage(requestErrorMessage(error));
      }
    }
  }

  void _removeImage() {
    if (ref.read(itemUploadProvider).isSubmitting) return;

    ref.read(itemUploadProvider.notifier).removeImage();
  }

  Future<void> _showCancelDialog() async {
    if (ref.read(itemUploadProvider).isSubmitting) return;

    final uploadState = ref.read(itemUploadProvider);

    if (guided) {
      if (await confirmTutorialExit(context) && mounted) _exit();
      return;
    }

    final hasContent =
        uploadState.selectedImage != null ||
        _memoController.text.trim().isNotEmpty ||
        _linkController.text.trim().isNotEmpty ||
        _extraLinkInputs.any(
          (input) =>
              input.urlController.text.trim().isNotEmpty ||
              input.memoController.text.trim().isNotEmpty,
        );

    if (!hasContent) {
      ref.read(itemUploadProvider.notifier).removeImage();
      if (mounted) popOrGoRoom(context);
      return;
    }

    final shouldExit = await AppConfirmDialog.show(
      context,
      title: '기록을 그만할까요?',
      message: '작성 중인 내용은 저장되지 않아요.',
      cancelText: '계속 작성',
      confirmText: '나가기',
    );

    if (shouldExit == true && mounted) {
      ref.read(itemUploadProvider.notifier).removeImage();
      popOrGoRoom(context);
    }
  }

  Future<void> _handleSubmit() async {
    final uploadState = ref.read(itemUploadProvider);

    if (uploadState.isSubmitting ||
        uploadState.isCheckingConsent ||
        uploadState.isUploading ||
        uploadState.isGeneratingTags ||
        (guided && _step != 7)) {
      return;
    }

    final furnitureTypeId = _selectedFurnitureTypeId;

    if (furnitureTypeId == null) {
      _showMessage('카테고리를 선택해 주세요.');
      return;
    }

    if (uploadState.selectedImage == null) {
      _showMessage('사진을 먼저 선택해 주세요.');
      return;
    }

    if (uploadState.isUploading) {
      _showMessage('사진 업로드가 진행 중입니다.');
      return;
    }

    if (uploadState.imageKey == null) {
      _showMessage('사진 업로드에 실패했습니다. 다시 선택해 주세요.');
      return;
    }

    try {
      final success = await ref
          .read(itemUploadProvider.notifier)
          .submit(
            furnitureTypeId: furnitureTypeId,
            floorNumber: widget.floorNumber,
            memo: _memoController.text.trim(),
            visibility: 'PUBLIC',
            linkUrl:
                _selectedCategory != null &&
                    _categories[_selectedCategory!].code == 'tv'
                ? _linkController.text.trim()
                : null,
            extraLinks:
                _selectedCategory != null &&
                    _categories[_selectedCategory!].code == 'tv'
                ? _extraLinkInputs
                      .where(
                        (input) => input.urlController.text.trim().isNotEmpty,
                      )
                      .map(
                        (input) => ItemExtraLink(
                          url: input.urlController.text.trim(),
                          memo: input.memoController.text.trim().isEmpty
                              ? null
                              : input.memoController.text.trim(),
                        ),
                      )
                      .toList()
                : const [],
          );

      if (!mounted) return;

      if (!success) {
        _showMessage('기록에 실패했습니다. 다시 시도해 주세요.');
        return;
      }

      if (guided) {
        widget.tutorial!
          ..typeId = furnitureTypeId
          ..furnitureCode = _categories[_selectedCategory!].code!
          ..furnitureName = _categories[_selectedCategory!].name
          ..photo = uploadState.selectedImageBytes
          ..itemId = ref.read(itemUploadProvider.notifier).savedItemId;
      } else {
        _showMessage('사진이 기록되었습니다.');
      }

      popOrGoRoom(context, furnitureTypeId);
    } catch (e) {
      debugPrint('아이템 기록 실패 원인: $e');

      if (!mounted) return;

      _showMessage('기록에 실패했습니다. 잠시 후 다시 시도해 주세요.');
    }
  }

  void _showMessage(String message) {
    showAppNotice(context, message);
  }

  Future<void> _showReportSheet() async {
    final uploadState = ref.read(itemUploadProvider);

    if (uploadState.analysisId == null ||
        uploadState.analysisStatus != 'COMPLETED' ||
        uploadState.isReporting ||
        uploadState.hasReported) {
      return;
    }

    final result = await showModalBottomSheet<ItemReportSelection>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const ItemReportBottomSheet(),
    );

    if (!mounted || result == null) return;

    final success = await ref
        .read(itemUploadProvider.notifier)
        .reportAnalysis(targets: result.targets, reason: result.reason);

    if (!mounted) return;

    if (success) {
      _showMessage('신고가 접수되었습니다.');
    } else {
      final message =
          ref.read(itemUploadProvider).errorMessage ?? '신고에 실패했어요. 다시 시도해 주세요.';
      _showMessage(message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uploadState = ref.watch(itemUploadProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _showCancelDialog();
      },
      child: TutorialCoach(
        step: _coach(uploadState),
        onExit: _exit,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: Column(
              children: [
                _buildHeader(uploadState),
                Expanded(
                  child: SingleChildScrollView(
                    padding: guided
                        ? const EdgeInsets.fromLTRB(10, 12, 10, 16)
                        : const EdgeInsets.fromLTRB(24, 14, 24, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildCategorySection(uploadState),
                        const SizedBox(height: 24),
                        _buildImageArea(uploadState),

                        if (_selectedCategory != null &&
                            _categories[_selectedCategory!].code == 'tv') ...[
                          const SizedBox(height: 20),
                          _buildLinkArea(uploadState),
                        ],

                        const SizedBox(height: 20),
                        _buildMemoSection(uploadState),

                        if (_selectedCategory != null &&
                            _categories[_selectedCategory!].code == 'tv') ...[
                          const SizedBox(height: 20),
                          _buildExtraLinksArea(uploadState),
                        ],

                        const SizedBox(height: 18),
                        _buildTagSection(uploadState),
                      ],
                    ),
                  ),
                ),
                _buildBottomButtons(uploadState),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(ItemUploadState state) {
    if (!guided) return _normalHeader(state);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      child: Row(
        children: [
          Material(
            color: AppColors.darkIvory,
            shape: const CircleBorder(),
            child: SizedBox(
              width: 46,
              height: 46,
              child: IconButton(
                onPressed: state.isSubmitting ? null : _showCancelDialog,
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close, size: 21, color: AppColors.black),
              ),
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              '어떤 취향을 기록할까요?',
              style: TextStyle(
                fontFamily: 'Pretendard',
                fontSize: 22,
                fontWeight: FontWeight.w600,
                height: 26 / 22,
                letterSpacing: -0.55,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _normalHeader(ItemUploadState state) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              '어떤 취향을 기록할까요?',
              style: TextStyle(
                fontFamily: 'Pretendard',
                fontSize: 22,
                fontWeight: FontWeight.w600,
                height: 26 / 22,
                letterSpacing: -0.55,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          Material(
            color: AppColors.darkIvory,
            shape: const CircleBorder(),
            child: SizedBox(
              width: 46,
              height: 46,
              child: IconButton(
                onPressed: state.isSubmitting ? null : _showCancelDialog,
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close, size: 21, color: AppColors.black),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageArea(ItemUploadState state) {
    final image = state.selectedImage;
    final imageBytes = state.selectedImageBytes;

    return GestureDetector(
      key: _photo,
      onTap: image == null ? _showImagePicker : null,
      child: Container(
        width: double.infinity,
        height: guided
            ? 198
            : image == null
            ? 181
            : null,
        decoration: BoxDecoration(
          color: AppColors.uploadBackground,
          borderRadius: BorderRadius.circular(14),
        ),
        child: CustomPaint(
          painter: const _DashedBorderPainter(
            color: AppColors.roomAccent,
            radius: 14,
          ),
          child: image == null || imageBytes == null
              ? _buildEmptyImage()
              : _buildSelectedImage(imageBytes, state),
        ),
      ),
    );
  }

  Widget _buildLinkArea(ItemUploadState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('링크'),
        const SizedBox(height: 8),
        TextField(
          controller: _linkController,
          enabled: !state.isSubmitting,
          keyboardType: TextInputType.url,
          maxLength: 500,
          style: const TextStyle(
            fontFamily: 'Pretendard',
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: AppColors.textPrimary,
          ),
          decoration: InputDecoration(
            hintText: '유튜브 링크를 붙여넣어 주세요',
            hintStyle: const TextStyle(
              fontFamily: 'Pretendard',
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
            filled: true,
            fillColor: AppColors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.darkIvory),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.darkIvory),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.roomAccent),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildExtraLinksArea(ItemUploadState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              '추가 링크',
              style: TextStyle(
                fontFamily: 'Pretendard',
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 5),
            const Text(
              '선택',
              style: TextStyle(
                fontFamily: 'Pretendard',
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),

        const Text(
          '대표 링크는 사진에 연결돼요. 함께 남기고 싶은 링크를 더 추가할 수 있어요.',
          softWrap: true,
          style: TextStyle(
            fontFamily: 'Pretendard',
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: AppColors.textSecondary,
            height: 1.4,
          ),
        ),

        const SizedBox(height: 10),

        ...List.generate(_extraLinkInputs.length, (index) {
          final input = _extraLinkInputs[index];

          return Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _extraLinkTextField(
                          controller: input.urlController,
                          hint: '링크를 붙여넣어 주세요',
                          maxLength: 500,
                          keyboardType: TextInputType.url,
                          enabled: !state.isSubmitting,
                        ),
                      ),
                      const SizedBox(width: 5),
                      GestureDetector(
                        onTap: state.isSubmitting
                            ? null
                            : () => _removeExtraLink(index),
                        child: SvgPicture.asset(
                          'assets/images/img_upload_delete_link.svg',
                          width: 25,
                          height: 25,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),

                  // URL 입력란과 동일한 너비로 맞춤
                  Row(
                    children: [
                      Expanded(
                        child: _extraLinkTextField(
                          controller: input.memoController,
                          hint: '이 링크에 대한 메모(선택)',
                          maxLength: 200,
                          keyboardType: TextInputType.text,
                          enabled: !state.isSubmitting,
                        ),
                      ),
                      const SizedBox(width: 30),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),

        if (_extraLinkInputs.length < 10)
          GestureDetector(
            onTap: state.isSubmitting ? null : _addExtraLink,
            child: Container(
              width: double.infinity,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
              ),
              child: CustomPaint(
                painter: const _DashedBorderPainter(
                  color: AppColors.roomAccent,
                  radius: 10,
                ),
                child: const Center(
                  child: Text(
                    '+ 링크 추가',
                    style: TextStyle(
                      fontFamily: 'Pretendard',
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _extraLinkTextField({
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
        fontSize: 12,
        color: AppColors.textPrimary,
      ),
      decoration: InputDecoration(
        counterText: '',
        hintText: hint,
        hintStyle: const TextStyle(
          fontFamily: 'Pretendard',
          fontSize: 11,
          color: AppColors.textSecondary,
        ),
        isDense: true,
        filled: true,
        fillColor: AppColors.white,
        constraints: const BoxConstraints(minHeight: 38),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: AppColors.darkIvory, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: AppColors.darkIvory, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: AppColors.roomAccent, width: 1),
        ),
      ),
    );
  }

  Widget _buildEmptyImage() {
    return const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        CircleAvatar(
          radius: 23,
          backgroundColor: AppColors.roomAccent,
          child: Icon(Icons.add, color: AppColors.black, size: 25),
        ),
        SizedBox(height: 10),
        Text(
          '사진을 올려주세요',
          style: TextStyle(
            fontFamily: 'Pretendard',
            color: AppColors.textSecondary,
            fontSize: 16,
            fontWeight: FontWeight.w400,
            letterSpacing: -0.4,
          ),
        ),
      ],
    );
  }

  Widget _buildSelectedImage(Uint8List imageBytes, ItemUploadState state) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Stack(
        children: [
          Image.memory(
            imageBytes,
            width: double.infinity,
            height: guided ? 198 : null,
            fit: guided ? BoxFit.cover : BoxFit.fitWidth,
          ),
          if (state.isUploading)
            Positioned.fill(
              child: Container(
                color: Colors.black45,
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: AppColors.white),
                      SizedBox(height: 10),
                      Text(
                        '사진 업로드 중...',
                        style: TextStyle(color: AppColors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Positioned(
            top: 8,
            right: 8,
            child: Row(
              children: [
                _imageActionButton(
                  Icons.refresh,
                  _showImagePicker,
                  state.isSubmitting,
                ),
                const SizedBox(width: 6),
                _imageActionButton(
                  Icons.delete_outline,
                  _removeImage,
                  state.isSubmitting,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _imageActionButton(
    IconData icon,
    VoidCallback onPressed,
    bool isSubmitting,
  ) {
    return Material(
      color: AppColors.white,
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: isSubmitting ? null : onPressed,
        icon: Icon(icon, color: AppColors.black, size: 20),
        visualDensity: VisualDensity.compact,
      ),
    );
  }

  Widget _buildCategorySection(ItemUploadState state) {
    final catalog = ref.watch(recordingFurnitureProvider(widget.floorNumber));

    return Column(
      key: _row,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('카테고리'),
        const SizedBox(height: 8),
        SizedBox(
          height: 90,
          child: ListView.separated(
            controller: _horizontal,
            scrollDirection: Axis.horizontal,
            itemCount: _categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final category = _categories[index];
              final selected = _selectedCategory == index;

              return GestureDetector(
                onTap: state.isSubmitting
                    ? null
                    : () {
                        if (catalog.isLoading) {
                          _showMessage('가구 정보를 불러오고 있어요. 잠시 후 다시 선택해 주세요.');
                          return;
                        }

                        if (category.code == null ||
                            catalog.asData?.value[category.code] == null) {
                          _showMessage(
                            category.code == 'box'
                                ? '상자 기록 기능은 준비 중이에요.'
                                : '${category.name}은 아직 방에 배치되지 않았어요.',
                          );
                          return;
                        }

                        if (guided) {
                          if (_step != 3 || index == _selectedCategory) {
                            return;
                          }

                          _selectedCategory = index;

                          unawaited(
                            ref
                                .read(itemUploadProvider.notifier)
                                .selectFurniture(
                                  catalog.asData!.value[category.code]!,
                                  skipAnalysis: category.code == 'box',
                                ),
                          );

                          setState(() {});
                          return;
                        }

                        setState(() {
                          _selectedCategory = index;

                          if (category.code != 'tv') {
                            _linkController.clear();
                          }
                        });

                        final furnitureTypeId =
                            catalog.asData!.value[category.code]!;

                        unawaited(
                          ref
                              .read(itemUploadProvider.notifier)
                              .selectFurniture(
                                furnitureTypeId,
                                skipAnalysis: category.code == 'box',
                              ),
                        );
                      },
                child: Container(
                  width: 90,
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.uploadBackground
                        : AppColors.white,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: selected
                          ? AppColors.roomAccent
                          : AppColors.darkIvory,
                      width: selected ? 1.5 : 1,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: AppColors.darkIvory,
                        blurRadius: 4,
                        spreadRadius: 0,
                        offset: Offset.zero,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(child: _buildCategoryIcon(category)),
                      const SizedBox(height: 5),
                      Text(
                        category.name,
                        style: const TextStyle(
                          fontFamily: 'Pretendard',
                          fontSize: 16,
                          fontWeight: FontWeight.w400,
                          letterSpacing: -0.4,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (catalog.hasError)
          TextButton(
            onPressed: () =>
                ref.invalidate(recordingFurnitureProvider(widget.floorNumber)),
            child: const Text('가구 정보를 불러오지 못했어요. 다시 시도'),
          ),
      ],
    );
  }

  Widget _buildCategoryIcon(_CategoryItem category) {
    if (category.imagePath == null) {
      return const SizedBox(width: 42, height: 42);
    }

    if (category.imagePath!.endsWith('.svg')) {
      return SvgPicture.asset(
        category.imagePath!,
        width: 42,
        height: 42,
        fit: BoxFit.contain,
      );
    }
    return Image.asset(
      category.imagePath!,
      width: 42,
      height: 42,
      fit: BoxFit.contain,
    );
  }

  Widget _buildMemoSection(ItemUploadState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('메모'),
        const SizedBox(height: 8),
        SizedBox(
          key: _memo,
          height: guided ? 52 : 56,
          child: TextField(
            controller: _memoController,
            maxLines: 1,
            maxLength: 200,
            style: const TextStyle(
              fontFamily: 'Pretendard',
              fontSize: 16,
              fontWeight: FontWeight.w400,
              letterSpacing: -0.4,
              color: Color(0xFF000000),
            ),
            decoration: InputDecoration(
              counterText: '',
              hintText: '오늘 발견한 취향에 대해 자유롭게 적어보세요',
              hintStyle: const TextStyle(
                fontFamily: 'Pretendard',
                fontSize: 16,
                fontWeight: FontWeight.w400,
                letterSpacing: -0.4,
                color: Color(0xFF545454),
              ),
              filled: true,
              fillColor: AppColors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 15,
                vertical: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: AppColors.darkIvory,
                  width: 1,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: AppColors.darkIvory,
                  width: 1,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: AppColors.darkIvory,
                  width: 1,
                ),
              ),
            ),
            enabled: !state.isSubmitting,
          ),
        ),
      ],
    );
  }

  Widget _buildTagSection(ItemUploadState state) {
    final aiConsented = state.aiPhotoConsented;

    return Column(
      key: _tags,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _sectionTitle(aiConsented ? 'AI가 추천하는 태그' : '태그'),
                  if (state.isGeneratingTags) ...[
                    const SizedBox(width: 8),
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(),
                    ),
                  ],
                ],
              ),
            ),
            if (aiConsented &&
                state.analysisId != null &&
                state.analysisStatus == 'COMPLETED' &&
                !state.hasReported)
              GestureDetector(
                onTap: state.isReporting ? null : _showReportSheet,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      SvgPicture.asset(
                        'assets/images/img_upload_flag.svg',
                        width: 16,
                        height: 16,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        '신고',
                        style: TextStyle(
                          fontFamily: 'Pretendard',
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                          color: AppColors.textSecondary,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),

        // AI 사진 분석 미동의 계정
        if (!aiConsented && state.imageKey != null)
          const Text(
            'AI 사진 분석에 동의하지 않아 태그 추천을 건너뛰었어요.',
            style: TextStyle(
              fontFamily: 'Pretendard',
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: AppColors.textSecondary,
            ),
          )
        // 사진 업로드 전 또는 동의 계정의 태그 표시
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: state.recommendedTags.isEmpty
                ? List.generate(
                    3,
                    (_) => FilterChip(
                      label: const Text('#'),
                      selected: false,
                      showCheckmark: false,
                      onSelected: null,
                      backgroundColor: AppColors.darkIvory,
                      disabledColor: AppColors.darkIvory,
                      selectedColor: AppColors.uploadBackground,
                      shape: const StadiumBorder(),
                      side: BorderSide.none,
                      labelStyle: const TextStyle(
                        fontFamily: 'Pretendard',
                        fontSize: 16,
                        fontWeight: FontWeight.w400,
                        height: 20 / 16,
                        letterSpacing: -0.4,
                        color: Color(0xFF4B4540),
                      ),
                    ),
                  )
                : state.recommendedTags.map((tag) {
                    final selected = state.selectedTags.contains(tag);

                    return FilterChip(
                      label: Text(tag),
                      selected: selected,
                      showCheckmark: false,
                      backgroundColor: AppColors.darkIvory,
                      selectedColor: AppColors.uploadBackground,
                      shape: const StadiumBorder(),
                      side: BorderSide(
                        color: selected
                            ? AppColors.roomAccent
                            : Colors.transparent,
                        width: 1,
                      ),
                      labelStyle: const TextStyle(
                        fontFamily: 'Pretendard',
                        fontSize: 16,
                        fontWeight: FontWeight.w400,
                        height: 20 / 16,
                        letterSpacing: -0.4,
                        color: Color(0xFF4B4540),
                      ),
                      onSelected: state.isSubmitting
                          ? null
                          : (_) {
                              ref
                                  .read(itemUploadProvider.notifier)
                                  .toggleTag(tag);
                            },
                    );
                  }).toList(),
          ),
      ],
    );
  }

  Widget _buildBottomButtons(ItemUploadState state) {
    return Container(
      color: AppColors.background,
      padding: guided
          ? const EdgeInsets.fromLTRB(10, 10, 10, 0)
          : const EdgeInsets.fromLTRB(24, 10, 24, 12),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 52,
              child: OutlinedButton(
                onPressed: state.isSubmitting ? null : _showCancelDialog,
                style: OutlinedButton.styleFrom(
                  padding: EdgeInsets.zero,
                  backgroundColor: AppColors.buttonSecondary,
                  foregroundColor: AppColors.textSecondary,
                  side: const BorderSide(color: AppColors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                child: const Text(
                  '취소하기',
                  style: TextStyle(
                    fontFamily: 'Pretendard',
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                    height: 19.78 / 18,
                    letterSpacing: -0.45,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: SizedBox(
              key: _save,
              height: guided ? 52 : 48,
              child: ElevatedButton(
                onPressed:
                    state.isSubmitting ||
                        state.isUploading ||
                        state.isCheckingConsent ||
                        state.isGeneratingTags
                    ? null
                    : _handleSubmit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.roomAccent,
                  disabledBackgroundColor: AppColors.disabled,
                  foregroundColor: AppColors.black,
                  disabledForegroundColor: AppColors.textSecondary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                child: state.isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.black,
                        ),
                      )
                    : const Text(
                        '기록하기',
                        style: TextStyle(
                          fontFamily: 'Pretendard',
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                          height: 19.78 / 18,
                          letterSpacing: -0.45,
                          color: AppColors.black,
                        ),
                      ),
              ),
            ),
          ),
        ],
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

class _ExtraLinkInput {
  final urlController = TextEditingController();
  final memoController = TextEditingController();

  void dispose() {
    urlController.dispose();
    memoController.dispose();
  }
}

class _CategoryItem {
  const _CategoryItem(this.name, {this.code, this.imagePath});

  final String name;
  final String? code;
  final String? imagePath;
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;

    final rect = Offset.zero & size;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(rect.deflate(1), Radius.circular(radius)),
      );

    for (final metric in path.computeMetrics()) {
      double distance = 0;

      while (distance < metric.length) {
        final end = (distance + 6).clamp(0.0, metric.length);

        canvas.drawPath(metric.extractPath(distance, end), paint);

        distance += 10;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.radius != radius;
  }
}
