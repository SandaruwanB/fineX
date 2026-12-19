import 'package:flutter_test/flutter_test.dart';
import 'package:finex/features/scheduled_payments/scheduled_payment_model.dart';

void main() {
  group('ScheduledPayment Model & Date Recurrence Tests', () {
    test('ScheduledPayment toMap and fromMap serialization', () {
      final now = DateTime(2026, 9, 9, 12, 0);
      final payment = ScheduledPayment(
        id: 'sch_001',
        title: 'Office Internet Fiber',
        amount: 3500.0,
        categoryId: 'cat_utilities',
        accountId: 'acc_main',
        frequency: 'MONTHLY',
        hour: 14,
        minute: 30,
        dayOfMonth: 15,
        isAutoDeduct: true,
        notifyOnDeduct: true,
        isActive: true,
        lastProcessedAt: null,
        nextDueAt: DateTime(2026, 9, 15, 14, 30),
        createdAt: now,
      );

      final map = payment.toMap();
      expect(map['id'], 'sch_001');
      expect(map['title'], 'Office Internet Fiber');
      expect(map['amount'], 3500.0);
      expect(map['frequency'], 'MONTHLY');
      expect(map['hour'], 14);
      expect(map['minute'], 30);
      expect(map['day_of_month'], 15);
      expect(map['is_auto_deduct'], 1);
      expect(map['notify_on_deduct'], 1);
      expect(map['is_active'], 1);

      final roundtrip = ScheduledPayment.fromMap(map);
      expect(roundtrip.id, 'sch_001');
      expect(roundtrip.title, 'Office Internet Fiber');
      expect(roundtrip.amount, 3500.0);
      expect(roundtrip.isAutoDeduct, true);
      expect(roundtrip.notifyOnDeduct, true);
      expect(roundtrip.isActive, true);
      expect(roundtrip.nextDueAt.day, 15);
    });

    test('Daily recurrence computes correct future time', () {
      final fromTime = DateTime(2026, 9, 9, 10, 0);
      final nextDue = ScheduledPayment.computeNextDue(
        frequency: 'DAILY',
        hour: 12,
        minute: 0,
        fromTime: fromTime,
      );

      expect(nextDue, DateTime(2026, 9, 9, 12, 0));

      final pastTime = DateTime(2026, 9, 9, 15, 0);
      final nextDueTomorrow = ScheduledPayment.computeNextDue(
        frequency: 'DAILY',
        hour: 12,
        minute: 0,
        fromTime: pastTime,
      );

      expect(nextDueTomorrow, DateTime(2026, 9, 10, 12, 0));
    });

    test('Monthly recurrence advances to target day in current or next month', () {
      final fromTime = DateTime(2026, 9, 9, 10, 0);
      final nextDue = ScheduledPayment.computeNextDue(
        frequency: 'MONTHLY',
        hour: 12,
        minute: 0,
        dayOfMonth: 15,
        fromTime: fromTime,
      );

      expect(nextDue, DateTime(2026, 9, 15, 12, 0));

      final lateTime = DateTime(2026, 9, 20, 10, 0);
      final nextDueNextMonth = ScheduledPayment.computeNextDue(
        frequency: 'MONTHLY',
        hour: 12,
        minute: 0,
        dayOfMonth: 15,
        fromTime: lateTime,
      );

      expect(nextDueNextMonth, DateTime(2026, 10, 15, 12, 0));
    });

    test('Annual recurrence advances to target month and day', () {
      final fromTime = DateTime(2026, 9, 9, 10, 0);
      final nextDueThisYear = ScheduledPayment.computeNextDue(
        frequency: 'ANNUALLY',
        hour: 12,
        minute: 0,
        monthOfYear: 12,
        dayOfYear: 25,
        fromTime: fromTime,
      );

      expect(nextDueThisYear, DateTime(2026, 12, 25, 12, 0));

      final lateTime = DateTime(2026, 9, 9, 10, 0);
      final nextDueNextYear = ScheduledPayment.computeNextDue(
        frequency: 'ANNUALLY',
        hour: 12,
        minute: 0,
        monthOfYear: 5,
        dayOfYear: 10,
        fromTime: lateTime,
      );

      expect(nextDueNextYear, DateTime(2027, 5, 10, 12, 0));
    });

    test('One-time schedule computes exact specific target date and time', () {
      final specificDate = DateTime(2026, 11, 20);
      final nextDue = ScheduledPayment.computeNextDue(
        frequency: 'ONE_TIME',
        hour: 16,
        minute: 45,
        specificDate: specificDate,
      );

      expect(nextDue, DateTime(2026, 11, 20, 16, 45));
    });
  });
}
