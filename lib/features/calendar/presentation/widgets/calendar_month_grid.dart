import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../data/calendar_models.dart';
import 'calendar_photo.dart';

const calendarWeekdays = ['일', '월', '화', '수', '목', '금', '토'];

/// 요일 줄 + 날짜 칸
class CalendarMonthGrid extends StatelessWidget {
  const CalendarMonthGrid({
    super.key,
    required this.month,
    required this.today,
    required this.days,
    required this.onDayTap,
    required this.onEmptyTodayTap,
    this.selectedDay,
    this.showEmptyToday = true,
  });

  /// 보여줄 달의 1일
  final DateTime month;

  /// 시각을 뺀 오늘 날짜
  final DateTime today;
  final Map<int, CalendarDay> days;
  final int? selectedDay;

  /// 불러오는 중에는 오늘 칸의 점선을 숨긴다.
  final bool showEmptyToday;
  final ValueChanged<DateTime> onDayTap;
  final VoidCallback onEmptyTodayTap;

  @override
  Widget build(BuildContext context) {
    final leading = month.weekday % 7; // 일요일이 첫 칸
    final lastDay = DateTime(month.year, month.month + 1, 0).day;
    final weeks = ((leading + lastDay) / 7).ceil();

    // 칸 높이가 고정이라 글자 크기 설정을 따르지 않는다.
    return MediaQuery.withNoTextScaling(
      child: Column(
        children: [
          SizedBox(
            height: 24,
            child: Row(
              children: [
                for (final (index, label) in calendarWeekdays.indexed)
                  Expanded(
                    child: Center(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontFamily: AppTextStyles.fontFamily,
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                          height: 1,
                          color: switch (index) {
                            0 => AppColors.calendarSunday,
                            6 => AppColors.calendarSaturday,
                            _ => AppColors.calendarCaption,
                          },
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 3),
          for (var week = 0; week < weeks; week++)
            Row(
              children: [
                for (var column = 0; column < 7; column++)
                  Expanded(
                    child: _cell(week * 7 + column - leading + 1, lastDay),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _cell(int day, int lastDay) {
    if (day < 1 || day > lastDay) return const SizedBox(height: 58);

    final date = DateTime(month.year, month.month, day);
    final record = days[day];
    final isToday = date == today;
    final isEmptyToday = isToday && record == null && showEmptyToday;

    final cell = SizedBox(
      height: 58,
      child: Column(
        children: [
          SizedBox(
            height: 18,
            child: Center(
              child: Text(
                '$day',
                style: TextStyle(
                  fontFamily: AppTextStyles.fontFamily,
                  fontSize: 11,
                  fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
                  height: 1,
                  color: isToday
                      ? AppColors.roomAccent
                      : date.isAfter(today)
                      ? AppColors.calendarFuture
                      : AppColors.textSecondary,
                ),
              ),
            ),
          ),
          SizedBox.square(
            dimension: 40,
            child: record != null
                ? _RecordTile(record: record, isSelected: selectedDay == day)
                : isEmptyToday
                ? const CustomPaint(painter: _DashedBorderPainter())
                : null,
          ),
        ],
      ),
    );

    if (record == null && !isEmptyToday) return cell;

    return Semantics(
      button: true,
      label: record != null
          ? '${month.month}월 $day일, 기록 ${record.count}개'
          : '오늘 기록하러 가기',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: record != null ? () => onDayTap(date) : onEmptyTodayTap,
        child: cell,
      ),
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({required this.record, required this.isSelected});

  final CalendarDay record;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        CalendarPhoto(url: record.thumbnailUrl, size: 40, radius: 10),
        if (isSelected)
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.roomAccent, width: 2),
              ),
            ),
          ),
        if (record.count > 1)
          Positioned(
            right: 2,
            bottom: 3,
            child: Container(
              height: 13,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              alignment: Alignment.center,
              decoration: const ShapeDecoration(
                color: AppColors.calendarBadge,
                shape: StadiumBorder(),
              ),
              child: Text(
                '+${record.count - 1}',
                style: const TextStyle(
                  fontFamily: AppTextStyles.fontFamily,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  height: 1,
                  color: AppColors.white,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 아직 기록이 없는 오늘 칸의 주황 점선
class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 1.5;
    final paint = Paint()
      ..color = AppColors.roomAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(strokeWidth / 2),
          const Radius.circular(10 - strokeWidth / 2),
        ),
      );
    for (final metric in path.computeMetrics()) {
      for (var start = 0.0; start < metric.length; start += 6) {
        canvas.drawPath(metric.extractPath(start, start + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) => false;
}
