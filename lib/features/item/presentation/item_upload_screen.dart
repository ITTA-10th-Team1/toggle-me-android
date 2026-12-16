import '../../../core/network/request_error_message.dart';
import '../../../core/widgets/room_navigation.dart';

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:toggle_me/app/theme/app_colors.dart';

import '../data/item_image_picker.dart';
import 'providers/item_upload_provider.dart';

import 'package:toggle_me/core/widgets/app_notice.dart';
import 'package:toggle_me/core/widgets/app_confirm_dialog.dart';

import 'item_report_bottom_sheet.dart';

class ItemUploadScreen extends ConsumerStatefulWidget {
  const ItemUploadScreen({super.key});

  @override
  ConsumerState<ItemUploadScreen> createState() => _ItemUploadScreenState();
}

class _ItemUploadScreenState extends ConsumerState<ItemUploadScreen> {
  final ItemImagePicker _imagePicker = ItemImagePicker();
  final TextEditingController _memoController = TextEditingController();

  int? _selectedCategory;

  final List<_CategoryItem> _categories = const [
    _CategoryItem('화장대'),
    _CategoryItem(
      '거울',
      code: 'mirror',
      imagePath: 'assets/images/img_upload_mirror.png',
    ),
    _CategoryItem('TV'),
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
    _CategoryItem('TV'),
    _CategoryItem('상자'),
  ];

  int? get _selectedFurnitureTypeId {
    final index = _selectedCategory;
    if (index == null) return null;
    return ref
        .read(recordingFurnitureProvider)
        .asData
        ?.value[_categories[index].code];
  }

  @override
  void dispose() {
    _memoController.dispose();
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
    final furnitureTypeId = _selectedFurnitureTypeId;
    if (furnitureTypeId == null) {
      _showMessage('카테고리를 먼저 선택해주세요.');
      return;
    }
    try {
      final image = source == ImageSource.gallery
          ? await _imagePicker.pickFromGallery()
          : await _imagePicker.pickFromCamera();
      if (!mounted || image == null) return;
      await ref
          .read(itemUploadProvider.notifier)
          .setImage(image, furnitureTypeId: furnitureTypeId);
      if (!mounted) return;
      final state = ref.read(itemUploadProvider);
      if (state.errorMessage != null) _showMessage(state.errorMessage!);
    } catch (error) {
      if (mounted) _showMessage(requestErrorMessage(error));
    }
  }

  void _removeImage() {
    if (ref.read(itemUploadProvider).isSubmitting) return;

    ref.read(itemUploadProvider.notifier).removeImage();
  }

  Future<void> _showCancelDialog() async {
    if (ref.read(itemUploadProvider).isSubmitting) return;

    final uploadState = ref.read(itemUploadProvider);

    final hasContent =
        uploadState.selectedImage != null ||
        _memoController.text.trim().isNotEmpty;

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
    final furnitureTypeId = _selectedFurnitureTypeId;

    if (_selectedCategory == null) {
      _showMessage('가구를 먼저 선택해 주세요.');
      return;
    }

    if (furnitureTypeId == null) {
      _showMessage('아직 등록할 수 없는 가구입니다.');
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

    if (uploadState.isGeneratingTags) {
      _showMessage('AI 분석이 완료된 후 기록할 수 있습니다.');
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
            memo: _memoController.text.trim(),
            visibility: 'PUBLIC',
          );

      if (!mounted) return;

      if (!success) {
        _showMessage('기록에 실패했습니다. 다시 시도해 주세요.');
        return;
      }

      _showMessage('사진이 기록되었습니다.');
      popOrGoRoom(context);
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
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Column(
            children: [
              _buildHeader(uploadState),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 14, 24, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildCategorySection(uploadState),
                      const SizedBox(height: 24),
                      _buildImageArea(uploadState),
                      const SizedBox(height: 24),
                      _buildMemoSection(uploadState),
                      const SizedBox(height: 24),
                      _buildTagSection(uploadState),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
              _buildBottomButtons(uploadState),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(ItemUploadState state) {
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
      onTap: image == null ? _showImagePicker : null,
      child: Container(
        width: double.infinity,
        height: image == null ? 181 : null,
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
            fit: BoxFit.fitWidth,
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
    final catalog = ref.watch(recordingFurnitureProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('카테고리'),
        const SizedBox(height: 8),
        SizedBox(
          height: 90,
          child: ListView.separated(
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
                          _showMessage('${category.name}은 아직 방에 배치되지 않았어요.');
                          return;
                        }
                        if (state.selectedImage != null) {
                          _showMessage('가구를 변경하려면 선택한 사진을 먼저 삭제해 주세요.');
                          return;
                        }

                        setState(() {
                          _selectedCategory = index;
                        });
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
                      _buildCategoryIcon(category),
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
            onPressed: () => ref.invalidate(recordingFurnitureProvider),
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
          height: 56,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _sectionTitle('AI가 추천하는 태그')),
            if (state.analysisId != null &&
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
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 12),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 52,
              child: OutlinedButton(
                onPressed: state.isSubmitting ? null : _showCancelDialog,
                style: OutlinedButton.styleFrom(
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
              height: 48,
              child: ElevatedButton(
                onPressed:
                    state.isSubmitting ||
                        state.isUploading ||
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
