/// Computed due-date information for a recurring monthly bill.
///
/// Pure Dart only.
class BillSchedule {
  const BillSchedule({required this.dueDate, required this.daysRemaining});

  /// Local calendar date of the next due day (midnight, no time component).
  final DateTime dueDate;

  /// Whole calendar days from today until [dueDate]; `0` when due today.
  final int daysRemaining;
}

/// Pure date math for recurring monthly bills.
///
/// All calculations use calendar dates (not elapsed 24-hour durations), so
/// daylight-saving transitions never shift a countdown by a day.
abstract final class BillScheduleHelper {
  /// Computes the next due date and days remaining relative to [now].
  ///
  /// [dueDayOfMonth] is defensively clamped to `1..31`. If the month has fewer
  /// days than requested (e.g., the 31st in February), the due date clamps to
  /// the last day of that month. A due day that has already passed rolls over
  /// to the next month; a bill due today yields `daysRemaining == 0`.
  static BillSchedule scheduleFor({
    required int dueDayOfMonth,
    required DateTime now,
  }) {
    final safeDueDay = _clampDueDay(dueDayOfMonth);
    final today = DateTime(now.year, now.month, now.day);

    final currentMonthDueDay = _clampToMonthLength(
      now.year,
      now.month,
      safeDueDay,
    );

    final DateTime dueDate;
    if (today.day <= currentMonthDueDay) {
      dueDate = DateTime(now.year, now.month, currentMonthDueDay);
    } else {
      final nextMonthYear = now.month == 12 ? now.year + 1 : now.year;
      final nextMonth = now.month == 12 ? 1 : now.month + 1;
      final nextMonthDueDay = _clampToMonthLength(
        nextMonthYear,
        nextMonth,
        safeDueDay,
      );
      dueDate = DateTime(nextMonthYear, nextMonth, nextMonthDueDay);
    }

    final daysRemaining = DateTime.utc(
      dueDate.year,
      dueDate.month,
      dueDate.day,
    ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;

    return BillSchedule(
      dueDate: dueDate,
      daysRemaining: daysRemaining < 0 ? 0 : daysRemaining,
    );
  }

  /// Convenience wrapper returning only the next due date.
  static DateTime nextDueDate({
    required int dueDayOfMonth,
    required DateTime now,
  }) {
    return scheduleFor(dueDayOfMonth: dueDayOfMonth, now: now).dueDate;
  }

  /// Convenience wrapper returning only the days remaining until the due date.
  static int daysRemaining({
    required int dueDayOfMonth,
    required DateTime now,
  }) {
    return scheduleFor(dueDayOfMonth: dueDayOfMonth, now: now).daysRemaining;
  }

  static int _clampDueDay(int day) {
    if (day < 1) {
      return 1;
    }
    if (day > 31) {
      return 31;
    }
    return day;
  }

  static int _clampToMonthLength(int year, int month, int dueDay) {
    // Day zero of the following month is the last day of [month].
    final daysInMonth = DateTime(year, month + 1, 0).day;
    return dueDay > daysInMonth ? daysInMonth : dueDay;
  }
}
