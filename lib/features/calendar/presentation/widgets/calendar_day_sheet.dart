import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/network/request_error_message.dart';
import '../../data/calendar_models.dart';
import '../providers/calendar_provider.dart';
import 'calendar_month_grid.dart';
import 'calendar_photo.dart';

/// 날짜를 눌렀을 때 그날 기록을 보여주는 바텀시트
Future<void> showCalendarDaySheet(
  BuildContext context, {
  required DateTime date,
  required int count,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true, // 하단 네비게이션 바까지 덮는다.
    isScrollControlled: true,
    backgroundColor: AppColors.white,
    elevation: 0,
    barrierColor: AppColors.calendarBarrier,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => _CalendarDaySheet(date: date, count: count),
  );
}

class _CalendarDaySheet extends ConsumerWidget {
  const _CalendarDaySheet({required this.date, required this.count});

  final DateTime date;

  /// 목록을 불러오기 전에 보여줄 기록 수
  final int count;

  Future<void> _openItem(BuildContext context, WidgetRef ref, int id) async {
    final deleted = await context.push<bool>('/items/$id');
    if (deleted != true || !context.mounted) return;

    // 상세에서 삭제했으면 달력·요약·목록을 다시 불러온다.
    ref.invalidate(calendarMonthProvider(DateTime(date.year, date.month)));
    ref.invalidate(calendarItemsProvider(date));
    try {
      final items = await ref.read(calendarItemsProvider(date).future);
      if (items.isEmpty && context.mounted) Navigator.of(context).pop();
    } catch (_) {
      // 실패하면 시트에 다시 시도 버튼이 보인다.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(calendarItemsProvider(date));
    final names = ref.watch(calendarFurnitureNamesProvider).value ?? const {};

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 12),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.photoPlaceholder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 13),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Text(
                    '${date.month}월 ${date.day}일 '
                    '(${calendarWeekdays[date.weekday % 7]})',
                    style: const TextStyle(
                      fontFamily: AppTextStyles.fontFamily,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      height: 24 / 18,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '기록 ${items.value?.length ?? count}개',
                    style: const TextStyle(
                      fontFamily: AppTextStyles.fontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      height: 24 / 13,
                      color: AppColors.calendarCaption,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 13),
            Flexible(child: _buildItems(context, ref, items, names)),
          ],
        ),
      ),
    );
  }

  Widget _buildItems(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<CalendarItem>> items,
    Map<int, String> names,
  ) {
    if (items.hasError && !items.isLoading) {
      return SizedBox(
        width: double.infinity,
        height: 120,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              requestErrorMessage(items.error!),
              textAlign: TextAlign.center,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            TextButton(
              onPressed: () => ref.invalidate(calendarItemsProvider(date)),
              child: const Text('다시 시도'),
            ),
          ],
        ),
      );
    }

    final list = items.value;
    if (list == null) {
      // 기록 수만큼 자리를 잡아 두어 시트 높이가 튀지 않게 한다.
      return SizedBox(
        height: count * 76 + (count - 1) * 14 + 32,
        child: const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, index) {
        final item = list[index];
        return _ItemRow(
          item: item,
          furnitureName: names[item.furnitureTypeId],
          // 첫 기록이 달력 칸의 대표 사진이다. 하나뿐이면 표시하지 않는다.
          isRepresentative: index == 0 && list.length > 1,
          onTap: () => _openItem(context, ref, item.id),
        );
      },
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.furnitureName,
    required this.isRepresentative,
    required this.onTap,
  });

  final CalendarItem item;
  final String? furnitureName;
  final bool isRepresentative;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final furnitureName = this.furnitureName;

    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              CalendarPhoto(url: item.imageUrl, size: 56, radius: 12),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (furnitureName != null || isRepresentative)
                      Row(
                        children: [
                          if (furnitureName != null) ...[
                            _Chip(label: furnitureName),
                            const SizedBox(width: 6),
                          ],
                          if (isRepresentative)
                            const _Chip(label: '대표', highlighted: true),
                        ],
                      ),
                    if (item.tags.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        item.tags.map((tag) => '#$tag').join(' '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: AppTextStyles.fontFamily,
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                          height: 17 / 13,
                          color: AppColors.calendarTag,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.arrow_forward_ios,
                size: 14,
                color: AppColors.calendarCaption,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, this.highlighted = false});

  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: ShapeDecoration(
        color: highlighted ? AppColors.uploadBackground : AppColors.white,
        shape: StadiumBorder(
          side: highlighted
              ? BorderSide.none
              : const BorderSide(color: AppColors.calendarChipBorder),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: AppTextStyles.fontFamily,
          fontSize: 11,
          fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
          height: 13 / 11,
          color: highlighted ? AppColors.roomAccent : AppColors.textSecondary,
        ),
      ),
    );
  }
}
