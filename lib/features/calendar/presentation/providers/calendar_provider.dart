import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../item/presentation/providers/item_upload_provider.dart';
import '../../data/calendar_models.dart';
import '../../data/calendar_repository.dart';

final calendarRepositoryProvider = Provider<CalendarRepository>((ref) {
  return CalendarRepository(ref.watch(apiClientProvider));
});

/// 한 달치 달력과 요약. key는 그 달 1일.
final calendarMonthProvider = FutureProvider.autoDispose
    .family<CalendarMonth, DateTime>((ref, month) async {
      final repository = ref.watch(calendarRepositoryProvider);
      final (days, summary) = await (
        repository.getDays(month),
        repository.getSummary(month),
      ).wait;
      return CalendarMonth(
        days: {for (final day in days) day.date.day: day},
        summary: summary,
      );
    }, retry: (_, _) => null);

/// 하루 기록 목록
final calendarItemsProvider = FutureProvider.autoDispose
    .family<List<CalendarItem>, DateTime>(
      (ref, date) => ref.watch(calendarRepositoryProvider).getItems(date),
      retry: (_, _) => null,
    );

/// 가구 ID별 이름
final calendarFurnitureNamesProvider =
    FutureProvider.autoDispose<Map<int, String>>(
      (ref) => ref.watch(calendarRepositoryProvider).getFurnitureNames(),
      retry: (_, _) => null,
    );
