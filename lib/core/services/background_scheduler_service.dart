import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';
import 'db_helper.dart';
import 'notification_service.dart';
import '../../features/scheduled_payments/scheduled_payment_model.dart';

const String scheduledPaymentsTaskKey = 'com.finex.scheduled_payments_task';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    try {
      final now = DateTime.now();
      final schedulesData = await DbHelper.getScheduledPayments();
      final schedules = schedulesData.map((m) => ScheduledPayment.fromMap(m)).toList();

      for (final schedule in schedules) {
        if (!schedule.isActive) continue;
        if (schedule.nextDueAt.isBefore(now) || schedule.nextDueAt.isAtSameMomentAs(now)) {
          final canAutoDeduct = schedule.isAutoDeduct;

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

            if (schedule.frequency == 'ONE_TIME') {
              final completed = schedule.copyWith(
                isActive: false,
                lastProcessedAt: now,
              );
              await DbHelper.updateScheduledPayment(schedule.id, completed.toMap());
            } else {
              await DbHelper.updateScheduleNextDue(schedule.id, nextDue.toIso8601String(), now.toIso8601String());
            }

            if (schedule.notifyOnDeduct) {
              final notifId = schedule.id.hashCode.abs() % 100000;
              await NotificationService().showPaymentProcessedNotification(
                id: notifId,
                title: schedule.frequency == 'ONE_TIME'
                    ? 'One-Time Payment Processed'
                    : 'Auto-Payment Processed',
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

            if (schedule.frequency == 'ONE_TIME') {
              final completed = schedule.copyWith(
                isActive: false,
              );
              await DbHelper.updateScheduledPayment(schedule.id, completed.toMap());
            } else {
              await DbHelper.updateScheduleNextDue(schedule.id, nextDue.toIso8601String(), null);
            }

            if (schedule.notifyOnDeduct) {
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
    } finally {
      await DbHelper.close();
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
