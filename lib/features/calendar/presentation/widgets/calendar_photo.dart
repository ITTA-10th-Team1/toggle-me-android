import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';

/// 달력 칸과 기록 목록에서 함께 쓰는 정사각형 사진
class CalendarPhoto extends StatelessWidget {
  const CalendarPhoto({
    super.key,
    required this.url,
    required this.size,
    required this.radius,
  });

  final String? url;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    const empty = ColoredBox(color: AppColors.photoPlaceholder);
    final url = this.url;

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox.square(
        dimension: size,
        child: url == null || url.isEmpty
            ? empty
            : ColoredBox(
                color: AppColors.photoPlaceholder,
                child: Image.network(
                  url,
                  fit: BoxFit.cover,
                  cacheWidth: (size * 4).round(),
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                  webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                  errorBuilder: (_, _, _) => empty,
                ),
              ),
      ),
    );
  }
}
