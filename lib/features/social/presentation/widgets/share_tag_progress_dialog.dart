import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';

class ShareTagProgressDialog extends StatelessWidget {
  const ShareTagProgressDialog({
    super.key,
    required this.tagCount,
    required this.requiredTags,
  });

  final int tagCount;
  final int requiredTags;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.background,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      constraints: const BoxConstraints(maxWidth: 300),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '해시태그가 조금 더 필요해요',
              textAlign: TextAlign.center,
              style: AppTextStyles.head3,
            ),
            const SizedBox(height: 12),
            Text(
              '취향을 공유하려면 해시태그가\n$requiredTags개 이상 모여야 해요',
              textAlign: TextAlign.center,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textSecondary,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 18),
            ExcludeSemantics(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    for (var i = 0; i < requiredTags; i++)
                      _TagMarker(collected: i < tagCount),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '지금 $tagCount개',
                    style: const TextStyle(
                      color: AppColors.roomAccent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextSpan(text: ' · ${requiredTags - tagCount}개만 더 모으면 돼요'),
                ],
              ),
              textAlign: TextAlign.center,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: AppButton(
                    label: '닫기',
                    onPressed: () => Navigator.of(context).pop(false),
                    variant: AppButtonVariant.secondary,
                    height: 45,
                    horizontalPadding: 6,
                    textStyle: AppTextStyles.body1,
                  ),
                ),
                Expanded(
                  child: AppButton(
                    label: '기록하러 가기',
                    onPressed: () => Navigator.of(context).pop(true),
                    variant: AppButtonVariant.primary,
                    backgroundColor: AppColors.roomAccent,
                    height: 45,
                    horizontalPadding: 6,
                    textStyle: AppTextStyles.body1,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TagMarker extends StatelessWidget {
  const _TagMarker({required this.collected});

  final bool collected;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 36,
    child: CustomPaint(
      foregroundPainter: collected ? null : const _DashedCircle(),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: collected ? AppColors.roomAccent : AppColors.white,
        ),
        child: Center(
          child: Text(
            '#',
            style: AppTextStyles.caption.copyWith(
              fontWeight: FontWeight.w700,
              color: collected ? AppColors.white : AppColors.primaryLight,
            ),
          ),
        ),
      ),
    ),
  );
}

class _DashedCircle extends CustomPainter {
  const _DashedCircle();

  @override
  void paint(Canvas canvas, Size size) {
    const dashLength = 3.0;
    final radius = size.shortestSide / 2 - .5;
    final arc = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: radius,
    );
    final paint = Paint()
      ..color = AppColors.roomAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final dashCount = (2 * math.pi * radius / (dashLength * 2)).round();
    for (var i = 0; i < dashCount; i++) {
      canvas.drawArc(
        arc,
        i * 2 * math.pi / dashCount,
        dashLength / radius,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashedCircle oldDelegate) => false;
}
