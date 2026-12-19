import 'package:expense_tracker/features/bills/domain/bill_schedule_helper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BillScheduleHelper.scheduleFor', () {
    test('same-month upcoming due date keeps month and counts days', () {
      final schedule = BillScheduleHelper.scheduleFor(
        dueDayOfMonth: 20,
        now: DateTime(2026, 2, 10, 22, 45),
      );

      expect(schedule.dueDate, DateTime(2026, 2, 20));
      expect(schedule.daysRemaining, 10);
    });

    test('already-passed due day rolls over to next month', () {
      final schedule = BillScheduleHelper.scheduleFor(
        dueDayOfMonth: 20,
        now: DateTime(2026, 2, 21, 9, 15),
      );

      expect(schedule.dueDate, DateTime(2026, 3, 20));
      expect(schedule.daysRemaining, 27);
    });

    test('December past due day rolls over to January next year', () {
      final schedule = BillScheduleHelper.scheduleFor(
        dueDayOfMonth: 5,
        now: DateTime(2026, 12, 21),
      );

      expect(schedule.dueDate, DateTime(2027, 1, 5));
      expect(schedule.daysRemaining, 15);
    });

    test('due day 31 clamps to Feb 28 in a non-leap year', () {
      final schedule = BillScheduleHelper.scheduleFor(
        dueDayOfMonth: 31,
        now: DateTime(2026, 2, 1),
      );

      expect(schedule.dueDate, DateTime(2026, 2, 28));
      expect(schedule.daysRemaining, 27);
    });

    test('due day 31 clamps to Feb 29 in a leap year', () {
      final schedule = BillScheduleHelper.scheduleFor(
        dueDayOfMonth: 31,
        now: DateTime(2028, 2, 1),
      );

      expect(schedule.dueDate, DateTime(2028, 2, 29));
      expect(schedule.daysRemaining, 28);
    });

    test('clamped Feb due date is due today on the last day of February', () {
      final nonLeapToday = BillScheduleHelper.scheduleFor(
        dueDayOfMonth: 31,
        now: DateTime(2026, 2, 28, 18, 30),
      );
      expect(nonLeapToday.dueDate, DateTime(2026, 2, 28));
      expect(nonLeapToday.daysRemaining, 0);

      final leapToday = BillScheduleHelper.scheduleFor(
        dueDayOfMonth: 31,
        now: DateTime(2028, 2, 29, 23, 59),
      );
      expect(leapToday.dueDate, DateTime(2028, 2, 29));
      expect(leapToday.daysRemaining, 0);

      final dayAfterNonLeap = BillScheduleHelper.scheduleFor(
        dueDayOfMonth: 31,
        now: DateTime(2026, 3, 1),
      );
      expect(dayAfterNonLeap.dueDate, DateTime(2026, 3, 31));
      expect(dayAfterNonLeap.daysRemaining, 30);
    });

    test('due today returns 0 days regardless of time of day', () {
      final schedule = BillScheduleHelper.scheduleFor(
        dueDayOfMonth: 20,
        now: DateTime(2026, 2, 20, 23, 59, 59),
      );

      expect(schedule.dueDate, DateTime(2026, 2, 20));
      expect(schedule.daysRemaining, 0);
    });

    test('defensively clamps out-of-range due days to 1..31', () {
      final tooLow = BillScheduleHelper.scheduleFor(
        dueDayOfMonth: 0,
        now: DateTime(2026, 2, 10),
      );
      expect(tooLow.dueDate, DateTime(2026, 3, 1));

      final tooHigh = BillScheduleHelper.scheduleFor(
        dueDayOfMonth: 40,
        now: DateTime(2028, 2, 1),
      );
      expect(tooHigh.dueDate, DateTime(2028, 2, 29));
      expect(tooHigh.daysRemaining, 28);
    });

    test('nextDueDate and daysRemaining convenience helpers agree', () {
      final now = DateTime(2026, 6, 16, 12);
      expect(
        BillScheduleHelper.nextDueDate(dueDayOfMonth: 15, now: now),
        DateTime(2026, 7, 15),
      );
      expect(BillScheduleHelper.daysRemaining(dueDayOfMonth: 15, now: now), 29);
    });
  });
}
