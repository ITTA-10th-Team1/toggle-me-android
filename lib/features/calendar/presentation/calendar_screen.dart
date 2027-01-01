import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../data/calendar_models.dart';
import 'providers/calendar_provider.dart';
import 'widgets/calendar_cards.dart';
import 'widgets/calendar_day_sheet.dart';
import 'widgets/calendar_month_grid.dart';

/// 무드캘린더. 하단 네비게이션 바는 이 화면을 감싸는 쪽(홈)에서 그린다.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key, this.now = DateTime.now});

  /// 테스트에서 오늘 날짜를 고정할 때만 바꾼다.
  final DateTime Function() now;

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late DateTime _month;
  int? _selectedDay;

  @override
  void initState() {
    super.initState();
    final now = widget.now();
    _month = DateTime(now.year, now.month);
  }

  void _moveMonth(int offset) {
    setState(() => _month = DateTime(_month.year, _month.month + offset));
  }

  Future<void> _refresh() async {
    final provider = calendarMonthProvider(_month);
    ref.invalidate(provider);
    try {
      await ref.read(provider.future);
    } catch (_) {
      // 실패하면 달력 아래에 다시 시도 버튼이 보인다.
    }
  }

  Future<void> _openDay(DateTime date, int count) async {
    setState(() => _selectedDay = date.day);
    await showCalendarDaySheet(context, date: date, count: count);
    if (mounted) setState(() => _selectedDay = null);
  }

  Future<void> _record() async {
    await context.push(AppRoutes.itemCreate);
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.now();
    final today = DateTime(now.year, now.month, now.day);
    final month = ref.watch(calendarMonthProvider(_month));
    final days = month.value?.days ?? const <int, CalendarDay>{};

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.roomAccent,
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(top: 16, bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  '무드캘린더',
                  style: AppTextStyles.head1.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 5),
              _MonthSelector(month: _month, onMove: _moveMonth),
              const SizedBox(height: 5),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 19),
                child: CalendarMonthGrid(
                  month: _month,
                  today: today,
                  days: days,
                  selectedDay: _selectedDay,
                  showEmptyToday: month.hasValue,
                  onDayTap: (date) => _openDay(date, days[date.day]!.count),
                  onEmptyTodayTap: _record,
                ),
              ),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _buildCard(month, today),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCard(AsyncValue<CalendarMonth> month, DateTime today) {
    if (month.hasError && !month.isLoading) {
      return CalendarCard(
        child: Column(
          children: [
            Text(
              '기록을 불러오지 못했어요.',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            TextButton(onPressed: _refresh, child: const Text('다시 시도')),
          ],
        ),
      );
    }

    final summary = month.value?.summary;
    if (summary == null) {
      return const Padding(
        padding: EdgeInsets.all(48),
        child: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    if (summary.itemCount == 0) {
      final isThisMonth =
          _month.year == today.year && _month.month == today.month;
      return CalendarEmptyCard(onRecord: isThisMonth ? _record : null);
    }

    final names = ref.watch(calendarFurnitureNamesProvider).value ?? const {};
    return CalendarSummaryCard(
      month: _month,
      summary: summary,
      furnitureName:
          names[summary.topFurnitureTypeId] ?? summary.topFurnitureName,
    );
  }
}

/// '< 2026년 12월 >'
class _MonthSelector extends StatelessWidget {
  const _MonthSelector({required this.month, required this.onMove});

  final DateTime month;
  final ValueChanged<int> onMove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 10),
      child: Row(
        children: [
          _arrow(Icons.arrow_back_ios_new, '이전 달', -1),
          const SizedBox(width: 4),
          Text(
            '${month.year}년 ${month.month}월',
            style: const TextStyle(
              fontFamily: AppTextStyles.fontFamily,
              fontSize: 17,
              fontWeight: FontWeight.w700,
              height: 21 / 17,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(width: 4),
          _arrow(Icons.arrow_forward_ios, '다음 달', 1),
        ],
      ),
    );
  }

  Widget _arrow(IconData icon, String tooltip, int offset) {
    return SizedBox.square(
      dimension: 44,
      child: IconButton(
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        onPressed: () => onMove(offset),
        icon: Icon(icon, size: 16, color: AppColors.textPrimary),
      ),
    );
  }
}
