import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/background_scheduler_service.dart';
import '../../core/services/db_helper.dart';
import '../../core/services/notification_service.dart';
import '../accounts/accounts_provider.dart';
import '../transactions/transactions_provider.dart';
import 'scheduled_payment_model.dart';

class ScheduledPaymentsState {
  final List<ScheduledPayment> schedules;
  final List<PendingPaymentAction> pendingActions;
  final bool isLoading;

  const ScheduledPaymentsState({
    this.schedules = const [],
    this.pendingActions = const [],
    this.isLoading = false,
  });

  ScheduledPaymentsState copyWith({
    List<ScheduledPayment>? schedules,
    List<PendingPaymentAction>? pendingActions,
    bool? isLoading,
  }) {
    return ScheduledPaymentsState(
      schedules: schedules ?? this.schedules,
      pendingActions: pendingActions ?? this.pendingActions,
      isLoading: isLoading ?? this.isLoading,
    );
  }

  double get monthlyCommitment {
    double total = 0.0;
    for (final s in schedules.where((s) => s.isActive)) {
      if (s.frequency == 'DAILY') {
        total += s.amount * 30;
      } else if (s.frequency == 'MONTHLY') {
        total += s.amount;
      } else if (s.frequency == 'ANNUALLY') {
        total += s.amount / 12;
      }
    }
    return total;
  }
}

class ScheduledPaymentsNotifier extends StateNotifier<ScheduledPaymentsState> {
  final Ref _ref;

  ScheduledPaymentsNotifier(this._ref) : super(const ScheduledPaymentsState()) {
    loadAll();
  }

  Future<void> loadAll() async {
    state = state.copyWith(isLoading: true);
    final schedulesData = await DbHelper.getScheduledPayments();
    final actionsData = await DbHelper.getPendingPaymentActions();

    final schedules = schedulesData.map((m) => ScheduledPayment.fromMap(m)).toList();
    final actions = actionsData.map((m) => PendingPaymentAction.fromMap(m)).toList();

    state = state.copyWith(
      schedules: schedules,
      pendingActions: actions,
      isLoading: false,
    );

    final hasActive = schedules.any((s) => s.isActive);
    await BackgroundSchedulerService.syncWorkerRegistration(hasActive);
  }

  Future<void> addSchedule({
    required String title,
    required double amount,
    required String categoryId,
    required String accountId,
    required String frequency,
    int hour = 12,
    int minute = 0,
    int? dayOfMonth,
    int? monthOfYear,
    int? dayOfYear,
    DateTime? specificDate,
    bool isAutoDeduct = true,
    bool notifyOnDeduct = true,
  }) async {
    final id = 'sched_${DateTime.now().millisecondsSinceEpoch}';
    final nextDueAt = ScheduledPayment.computeNextDue(
      frequency: frequency,
      hour: hour,
      minute: minute,
      dayOfMonth: dayOfMonth,
      monthOfYear: monthOfYear,
      dayOfYear: dayOfYear,
      specificDate: specificDate,
    );

    final schedule = ScheduledPayment(
      id: id,
      title: title,
      amount: amount,
      categoryId: categoryId,
      accountId: accountId,
      frequency: frequency,
      hour: hour,
      minute: minute,
      dayOfMonth: dayOfMonth,
      monthOfYear: monthOfYear,
      dayOfYear: dayOfYear,
      isAutoDeduct: isAutoDeduct,
      notifyOnDeduct: notifyOnDeduct,
      isActive: true,
      nextDueAt: nextDueAt,
      createdAt: DateTime.now(),
    );

    await DbHelper.insertScheduledPayment(schedule.toMap());
    if (notifyOnDeduct) {
      await NotificationService().requestPermission();
    }
    await loadAll();
  }

  Future<void> updateSchedule(ScheduledPayment schedule) async {
    await DbHelper.updateScheduledPayment(schedule.id, schedule.toMap());
    await loadAll();
  }

  Future<void> deleteSchedule(String id) async {
    await DbHelper.deleteScheduledPayment(id);
    await loadAll();
  }

  Future<void> toggleActive(String id, bool isActive) async {
    final schedule = state.schedules.firstWhere((s) => s.id == id);
    DateTime nextDue = schedule.nextDueAt;
    if (isActive && nextDue.isBefore(DateTime.now()) && schedule.frequency != 'ONE_TIME') {
      nextDue = ScheduledPayment.computeNextDue(
        frequency: schedule.frequency,
        hour: schedule.hour,
        minute: schedule.minute,
        dayOfMonth: schedule.dayOfMonth,
        monthOfYear: schedule.monthOfYear,
        dayOfYear: schedule.dayOfYear,
      );
    }

    final updated = schedule.copyWith(
      isActive: isActive,
      nextDueAt: nextDue,
    );

    await DbHelper.updateScheduledPayment(id, updated.toMap());
    await loadAll();
  }

  /// Processes all scheduled payments that are due right now.
  Future<int> processDuePayments() async {
    try {
      final now = DateTime.now();
      int processedCount = 0;

    final schedulesData = await DbHelper.getScheduledPayments();
    final schedules = schedulesData.map((m) => ScheduledPayment.fromMap(m)).toList();

    for (final schedule in schedules) {
      if (!schedule.isActive) continue;

      if (schedule.nextDueAt.isBefore(now) || schedule.nextDueAt.isAtSameMomentAs(now)) {
        final canAutoDeduct = schedule.isAutoDeduct;

        if (canAutoDeduct) {
          // 1. Post expense transaction automatically
          await _ref.read(transactionsProvider.notifier).addTransaction(
                flowDirection: 'OUTFLOW',
                transactionType: 'EXPENSE',
                amount: schedule.amount,
                categoryId: schedule.categoryId,
                accountId: schedule.accountId,
                baseCurrencyAmount: schedule.amount,
                exchangeRate: 1.0,
                timestamp: now,
                description: 'Auto-Scheduled: ${schedule.title}',
              );

          // 2. Advance next due date or complete one-time
          if (schedule.frequency == 'ONE_TIME') {
            final completed = schedule.copyWith(
              isActive: false,
              lastProcessedAt: now,
            );
            await DbHelper.updateScheduledPayment(schedule.id, completed.toMap());
          } else {
            final nextDue = ScheduledPayment.computeNextDue(
              frequency: schedule.frequency,
              hour: schedule.hour,
              minute: schedule.minute,
              dayOfMonth: schedule.dayOfMonth,
              monthOfYear: schedule.monthOfYear,
              dayOfYear: schedule.dayOfYear,
              fromTime: now,
            );

            await DbHelper.updateScheduleNextDue(
              schedule.id,
              nextDue.toIso8601String(),
              now.toIso8601String(),
            );
          }

          // 3. Send notification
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

          processedCount++;
        } else {
          // Manual Approval Required: Create PendingPaymentAction
          final actionId = 'action_${schedule.id}_${now.millisecondsSinceEpoch}';
          final action = PendingPaymentAction(
            id: actionId,
            scheduleId: schedule.id,
            title: schedule.title,
            amount: schedule.amount,
            categoryId: schedule.categoryId,
            accountId: schedule.accountId,
            frequency: schedule.frequency,
            dueDate: schedule.nextDueAt,
            status: 'PENDING',
            createdAt: now,
          );

          await DbHelper.insertPendingPaymentAction(action.toMap());

          if (schedule.frequency == 'ONE_TIME') {
            final completed = schedule.copyWith(
              isActive: false,
            );
            await DbHelper.updateScheduledPayment(schedule.id, completed.toMap());
          } else {
            final nextDue = ScheduledPayment.computeNextDue(
              frequency: schedule.frequency,
              hour: schedule.hour,
              minute: schedule.minute,
              dayOfMonth: schedule.dayOfMonth,
              monthOfYear: schedule.monthOfYear,
              dayOfYear: schedule.dayOfYear,
              fromTime: now,
            );

            await DbHelper.updateScheduleNextDue(
              schedule.id,
              nextDue.toIso8601String(),
              null,
            );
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

    if (processedCount > 0) {
      await _ref.read(accountsProvider.notifier).loadAccounts();
      await _ref.read(transactionsProvider.notifier).loadTransactions();
    }

    await loadAll();
    return processedCount;
    } catch (_) {
      return 0;
    }
  }

  Future<void> approvePendingPayment(PendingPaymentAction action) async {
    final now = DateTime.now();
    await _ref.read(transactionsProvider.notifier).addTransaction(
          flowDirection: 'OUTFLOW',
          transactionType: 'EXPENSE',
          amount: action.amount,
          categoryId: action.categoryId,
          accountId: action.accountId,
          baseCurrencyAmount: action.amount,
          exchangeRate: 1.0,
          timestamp: now,
          description: 'Scheduled Payment: ${action.title}',
        );

    final matchSchedule = state.schedules.where((s) => s.id == action.scheduleId).firstOrNull;
    if (matchSchedule != null && matchSchedule.frequency == 'ONE_TIME') {
      final updated = matchSchedule.copyWith(
        isActive: false,
        lastProcessedAt: now,
      );
      await DbHelper.updateScheduledPayment(matchSchedule.id, updated.toMap());
    }

    await DbHelper.deletePendingPaymentAction(action.id);
    await _ref.read(accountsProvider.notifier).loadAccounts();
    await _ref.read(transactionsProvider.notifier).loadTransactions();
    await loadAll();
  }

  Future<void> skipPendingPayment(PendingPaymentAction action) async {
    await DbHelper.deletePendingPaymentAction(action.id);
    await loadAll();
  }
}

final scheduledPaymentsProvider =
    StateNotifierProvider<ScheduledPaymentsNotifier, ScheduledPaymentsState>((ref) {
  return ScheduledPaymentsNotifier(ref);
});
