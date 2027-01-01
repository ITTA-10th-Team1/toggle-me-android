import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../data/calendar_models.dart';

/// 달력 아래 흰 카드의 공통 모양
class CalendarCard extends StatelessWidget {
  const CalendarCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }
}

/// 'N월 요약' 카드
class CalendarSummaryCard extends StatelessWidget {
  const CalendarSummaryCard({
    super.key,
    required this.month,
    required this.summary,
    this.furnitureName,
  });

  final DateTime month;
  final CalendarSummary summary;
  final String? furnitureName;

  @override
  Widget build(BuildContext context) {
    return CalendarCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${month.month}월 요약',
            style: const TextStyle(
              fontFamily: AppTextStyles.fontFamily,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              height: 18 / 15,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Stat(label: '기록', value: '${summary.itemCount}개'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Stat(label: '가장 많이 채운 가구', value: furnitureName ?? '-'),
              ),
            ],
          ),
          if (summary.topTags.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('많이 나온 태그 TOP 3', style: _captionStyle),
            const SizedBox(height: 7),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (index, tag) in summary.topTags.take(3).indexed)
                  _RankedTag(rank: index + 1, tag: tag),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 기록이 없는 달의 카드
class CalendarEmptyCard extends StatelessWidget {
  const CalendarEmptyCard({super.key, this.onRecord});

  /// 이번 달에만 넘긴다. 지난달·다음 달에는 기록할 수 없어 버튼을 숨긴다.
  final VoidCallback? onRecord;

  @override
  Widget build(BuildContext context) {
    final onRecord = this.onRecord;

    return CalendarCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Text(
            onRecord != null ? '이번 달 첫 취향을 기록해볼까요?' : '이 달에는 기록이 없어요',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: AppTextStyles.fontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              height: 20 / 16,
              color: AppColors.textPrimary,
            ),
          ),
          if (onRecord != null) ...[
            const SizedBox(height: 10),
            const Text(
              '기록하면 그날 칸에 사진이 채워져요',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppTextStyles.fontFamily,
                fontSize: 13,
                fontWeight: FontWeight.w400,
                height: 17 / 13,
                color: AppColors.calendarCaption,
              ),
            ),
            const SizedBox(height: 12),
            AppButton(
              label: '기록하러 가기',
              onPressed: onRecord,
              variant: AppButtonVariant.primary,
              backgroundColor: AppColors.roomAccent,
              width: 200,
              height: 48,
              textStyle: const TextStyle(
                fontFamily: AppTextStyles.fontFamily,
                fontSize: 15,
                fontWeight: FontWeight.w500,
                height: 1.2,
                color: AppColors.white,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _captionStyle,
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: AppTextStyles.fontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              height: 20 / 16,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _RankedTag extends StatelessWidget {
  const _RankedTag({required this.rank, required this.tag});

  final int rank;
  final String tag;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: const ShapeDecoration(
        color: AppColors.darkIvory,
        shape: StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$rank',
            style: const TextStyle(
              fontFamily: AppTextStyles.fontFamily,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              height: 16 / 11,
              color: AppColors.roomAccent,
            ),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              '#$tag',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: AppTextStyles.fontFamily,
                fontSize: 13,
                fontWeight: FontWeight.w400,
                height: 16 / 13,
                color: AppColors.calendarTag,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const _captionStyle = TextStyle(
  fontFamily: AppTextStyles.fontFamily,
  fontSize: 11,
  fontWeight: FontWeight.w400,
  height: 14 / 11,
  color: AppColors.calendarCaption,
);
