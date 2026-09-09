import 'package:workmanager/workmanager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'db_helper.dart';
import 'notification_service.dart';
import '../../features/scheduled_payments/scheduled_payment_model.dart';

const String scheduledPaymentsTaskKey = 'com.finex.scheduled_payments_task';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isDailyAuto = prefs.getBool('auto_daily_payments_enabled') ?? true;
      final isMonthlyAuto = prefs.getBool('auto_monthly_payments_enabled') ?? true;
      final isAnnualAuto = prefs.getBool('auto_annual_payments_enabled') ?? true;
      final isNotifyEnabled = prefs.getBool('notify_scheduled_payments_enabled') ?? true;

      final now = DateTime.now();
      final schedulesData = await DbHelper.getScheduledPayments();
      final schedules = schedulesData.map((m) => ScheduledPayment.fromMap(m)).toList();

      for (final schedule in schedules) {
        if (!schedule.isActive) continue;
        if (schedule.nextDueAt.isBefore(now) || schedule.nextDueAt.isAtSameMomentAs(now)) {
          bool canAutoDeduct = schedule.isAutoDeduct;
          if (schedule.frequency == 'DAILY' && !isDailyAuto) canAutoDeduct = false;
          if (schedule.frequency == 'MONTHLY' && !isMonthlyAuto) canAutoDeduct = false;
          if (schedule.frequency == 'ANNUALLY' && !isAnnualAuto) canAutoDeduct = false;

          final nextDue = ScheduledPayment.computeNextDue(
            frequency: schedule.frequency,
            hour: schedule.hour,
            minute: schedule.minute,
            dayOfMonth: schedule.dayOfMonth,
            monthOfYear: schedule.monthOfYear,
            dayOfYear: schedule.dayOfYear,
            fromTime: now,
          );

          if (canAutoDeduct) {
            final txId = DateTime.now().millisecondsSinceEpoch.toString();
            final txMap = {
              'id': txId,
              'flow_direction': 'OUTFLOW',
              'transaction_type': 'EXPENSE',
              'amount': schedule.amount,
              'category_id': schedule.categoryId,
              'account_id': schedule.accountId,
              'transfer_target_account_id': null,
              'base_currency_amount': schedule.amount,
              'exchange_rate': 1.0,
              'timestamp': now.toIso8601String(),
              'description': 'Auto-Scheduled: ${schedule.title}',
              'is_tax_deductible': 0,
            };
            await DbHelper.insertTransactionWithReconciliation(txMap, []);
            await DbHelper.updateScheduleNextDue(schedule.id, nextDue.toIso8601String(), now.toIso8601String());

            if (schedule.notifyOnDeduct && isNotifyEnabled) {
              final notifId = schedule.id.hashCode.abs() % 100000;
              await NotificationService().showPaymentProcessedNotification(
                id: notifId,
                title: 'Auto-Payment Processed',
                body: 'Deducted ${schedule.amount.toStringAsFixed(2)} for ${schedule.title}',
              );
            }
          } else {
            final actionId = 'action_${schedule.id}_${now.millisecondsSinceEpoch}';
            final actionMap = {
              'id': actionId,
              'schedule_id': schedule.id,
              'title': schedule.title,
              'amount': schedule.amount,
              'category_id': schedule.categoryId,
              'account_id': schedule.accountId,
              'frequency': schedule.frequency,
              'due_date': schedule.nextDueAt.toIso8601String(),
              'status': 'PENDING',
              'created_at': now.toIso8601String(),
            };
            await DbHelper.insertPendingPaymentAction(actionMap);
            await DbHelper.updateScheduleNextDue(schedule.id, nextDue.toIso8601String(), null);

            if (isNotifyEnabled) {
              final notifId = schedule.id.hashCode.abs() % 100000;
              await NotificationService().showPendingApprovalNotification(
                id: notifId,
                title: 'Scheduled Payment Due: ${schedule.title}',
                body: '${schedule.amount.toStringAsFixed(2)} is due for payment. Open fineX to approve or skip.',
              );
            }
          }
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  });
}

class BackgroundSchedulerService {
  static Future<void> initialize() => init();

  static Future<void> init() async {
    try {
      await Workmanager().initialize(callbackDispatcher);

      await Workmanager().registerPeriodicTask(
        'finex_scheduled_payments_periodic',
        scheduledPaymentsTaskKey,
        frequency: const Duration(minutes: 15),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
        constraints: Constraints(
          networkType: NetworkType.notRequired,
        ),
      );
    } catch (_) {}
  }
}
