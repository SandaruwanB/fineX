import 'dart:io';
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
    // Open an independent SQLCipher handle so closing it never closes the foreground UI DB
    DbHelper.setIsolatedMode(true);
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
            final txId = 'sched_${schedule.id}_${DateTime.now().microsecondsSinceEpoch}';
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
            final actionId = 'action_${schedule.id}_${DateTime.now().microsecondsSinceEpoch}';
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
      // Always release the SQLCipher handle so the foreground app never hits a DB lock
      await DbHelper.close();
    }
  });
}

class BackgroundSchedulerService {
  static const String _uniquePeriodicWorkName = 'finex_scheduled_payments_periodic';
  static bool _isInitialized = false;

  static Future<void> initialize() => init();

  static Future<void> init() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      if (!_isInitialized) {
        await Workmanager().initialize(callbackDispatcher);
        _isInitialized = true;
      }
      // Only keep the background worker registered if there are active schedules
      final schedulesData = await DbHelper.getScheduledPayments();
      final hasActive = schedulesData.any(
        (m) => m['is_active'] == 1 || m['is_active'] == true,
      );
      await syncWorkerRegistration(hasActive);
    } catch (_) {}
  }

  /// Registers the hourly background worker when active schedules exist, or
  /// cancels it completely when none are active to eliminate idle wakeups.
  static Future<void> syncWorkerRegistration(bool hasActiveSchedules) async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      if (!_isInitialized) {
        await Workmanager().initialize(callbackDispatcher);
        _isInitialized = true;
      }
      if (hasActiveSchedules) {
        await Workmanager().registerPeriodicTask(
          _uniquePeriodicWorkName,
          scheduledPaymentsTaskKey,
          frequency: const Duration(hours: 1),
          initialDelay: const Duration(minutes: 15),
          existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
          constraints: Constraints(
            networkType: NetworkType.notRequired,
          ),
        );
      } else {
        await Workmanager().cancelByUniqueName(_uniquePeriodicWorkName);
      }
    } catch (_) {}
  }
}
