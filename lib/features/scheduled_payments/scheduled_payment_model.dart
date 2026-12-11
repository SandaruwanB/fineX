import 'package:flutter/material.dart';

class ScheduledPayment {
  final String id;
  final String title;
  final double amount;
  final String categoryId;
  final String accountId;
  final String frequency; // 'DAILY', 'MONTHLY', 'ANNUALLY'
  final int hour;
  final int minute;
  final int? dayOfMonth; // 1-31
  final int? monthOfYear; // 1-12
  final int? dayOfYear; // 1-31
  final bool isAutoDeduct;
  final bool notifyOnDeduct;
  final bool isActive;
  final DateTime? lastProcessedAt;
  final DateTime nextDueAt;
  final DateTime createdAt;

  const ScheduledPayment({
    required this.id,
    required this.title,
    required this.amount,
    required this.categoryId,
    required this.accountId,
    required this.frequency,
    this.hour = 12,
    this.minute = 0,
    this.dayOfMonth,
    this.monthOfYear,
    this.dayOfYear,
    this.isAutoDeduct = true,
    this.notifyOnDeduct = true,
    this.isActive = true,
    this.lastProcessedAt,
    required this.nextDueAt,
    required this.createdAt,
  });

  TimeOfDay get executionTime => TimeOfDay(hour: hour, minute: minute);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'amount': amount,
      'category_id': categoryId,
      'account_id': accountId,
      'frequency': frequency,
      'hour': hour,
      'minute': minute,
      'day_of_month': dayOfMonth,
      'month_of_year': monthOfYear,
      'day_of_year': dayOfYear,
      'is_auto_deduct': isAutoDeduct ? 1 : 0,
      'notify_on_deduct': notifyOnDeduct ? 1 : 0,
      'is_active': isActive ? 1 : 0,
      'last_processed_at': lastProcessedAt?.toIso8601String(),
      'next_due_at': nextDueAt.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ScheduledPayment.fromMap(Map<String, dynamic> map) {
    return ScheduledPayment(
      id: map['id'] as String,
      title: map['title'] as String,
      amount: (map['amount'] as num).toDouble(),
      categoryId: map['category_id'] as String,
      accountId: map['account_id'] as String,
      frequency: map['frequency'] as String,
      hour: (map['hour'] as int?) ?? 12,
      minute: (map['minute'] as int?) ?? 0,
      dayOfMonth: map['day_of_month'] as int?,
      monthOfYear: map['month_of_year'] as int?,
      dayOfYear: map['day_of_year'] as int?,
      isAutoDeduct: map['is_auto_deduct'] == 1 || map['is_auto_deduct'] == true,
      notifyOnDeduct: map['notify_on_deduct'] == 1 || map['notify_on_deduct'] == true,
      isActive: map['is_active'] == 1 || map['is_active'] == true,
      lastProcessedAt: map['last_processed_at'] != null
          ? DateTime.tryParse(map['last_processed_at'] as String)
          : null,
      nextDueAt: DateTime.parse(map['next_due_at'] as String),
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  ScheduledPayment copyWith({
    String? id,
    String? title,
    double? amount,
    String? categoryId,
    String? accountId,
    String? frequency,
    int? hour,
    int? minute,
    int? dayOfMonth,
    int? monthOfYear,
    int? dayOfYear,
    bool? isAutoDeduct,
    bool? notifyOnDeduct,
    bool? isActive,
    DateTime? lastProcessedAt,
    DateTime? nextDueAt,
    DateTime? createdAt,
  }) {
    return ScheduledPayment(
      id: id ?? this.id,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      categoryId: categoryId ?? this.categoryId,
      accountId: accountId ?? this.accountId,
      frequency: frequency ?? this.frequency,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      dayOfMonth: dayOfMonth ?? this.dayOfMonth,
      monthOfYear: monthOfYear ?? this.monthOfYear,
      dayOfYear: dayOfYear ?? this.dayOfYear,
      isAutoDeduct: isAutoDeduct ?? this.isAutoDeduct,
      notifyOnDeduct: notifyOnDeduct ?? this.notifyOnDeduct,
      isActive: isActive ?? this.isActive,
      lastProcessedAt: lastProcessedAt ?? this.lastProcessedAt,
      nextDueAt: nextDueAt ?? this.nextDueAt,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// Calculates the next due date based on recurrence rule after a reference point.
  static DateTime computeNextDue({
    required String frequency,
    required int hour,
    required int minute,
    int? dayOfMonth,
    int? monthOfYear,
    int? dayOfYear,
    DateTime? specificDate,
    DateTime? fromTime,
  }) {
    final now = fromTime ?? DateTime.now();

    if (frequency == 'ONE_TIME') {
      if (specificDate != null) {
        return DateTime(specificDate.year, specificDate.month, specificDate.day, hour, minute);
      }
      DateTime candidate = DateTime(now.year, now.month, now.day, hour, minute);
      if (candidate.isBefore(now)) {
        candidate = candidate.add(const Duration(days: 1));
      }
      return candidate;
    }

    if (frequency == 'DAILY') {
      DateTime candidate = DateTime(now.year, now.month, now.day, hour, minute);
      if (candidate.isBefore(now) || candidate.isAtSameMomentAs(now)) {
        candidate = candidate.add(const Duration(days: 1));
      }
      return candidate;
    }

    if (frequency == 'MONTHLY') {
      final targetDay = (dayOfMonth ?? 1).clamp(1, 31);
      
      // Candidate for current month
      final daysInCurrentMonth = DateTime(now.year, now.month + 1, 0).day;
      final safeDay = targetDay.clamp(1, daysInCurrentMonth);
      DateTime candidate = DateTime(now.year, now.month, safeDay, hour, minute);

      if (candidate.isBefore(now) || candidate.isAtSameMomentAs(now)) {
        // Next month
        final nextMonthYear = now.month == 12 ? now.year + 1 : now.year;
        final nextMonth = now.month == 12 ? 1 : now.month + 1;
        final daysInNextMonth = DateTime(nextMonthYear, nextMonth + 1, 0).day;
        final safeNextDay = targetDay.clamp(1, daysInNextMonth);
        candidate = DateTime(nextMonthYear, nextMonth, safeNextDay, hour, minute);
      }
      return candidate;
    }

    if (frequency == 'ANNUALLY') {
      final targetMonth = (monthOfYear ?? 1).clamp(1, 12);
      final targetDay = (dayOfYear ?? 1).clamp(1, 31);

      final daysInMonthThisYear = DateTime(now.year, targetMonth + 1, 0).day;
      final safeDay = targetDay.clamp(1, daysInMonthThisYear);
      DateTime candidate = DateTime(now.year, targetMonth, safeDay, hour, minute);

      if (candidate.isBefore(now) || candidate.isAtSameMomentAs(now)) {
        final nextYear = now.year + 1;
        final daysInMonthNextYear = DateTime(nextYear, targetMonth + 1, 0).day;
        final safeNextDay = targetDay.clamp(1, daysInMonthNextYear);
        candidate = DateTime(nextYear, targetMonth, safeNextDay, hour, minute);
      }
      return candidate;
    }

    // Default fallback
    return now.add(const Duration(days: 1));
  }
}

class PendingPaymentAction {
  final String id;
  final String scheduleId;
  final String title;
  final double amount;
  final String categoryId;
  final String accountId;
  final String frequency;
  final DateTime dueDate;
  final String status; // 'PENDING', 'APPROVED', 'SKIPPED'
  final DateTime createdAt;

  const PendingPaymentAction({
    required this.id,
    required this.scheduleId,
    required this.title,
    required this.amount,
    required this.categoryId,
    required this.accountId,
    required this.frequency,
    required this.dueDate,
    this.status = 'PENDING',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'schedule_id': scheduleId,
      'title': title,
      'amount': amount,
      'category_id': categoryId,
      'account_id': accountId,
      'frequency': frequency,
      'due_date': dueDate.toIso8601String(),
      'status': status,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory PendingPaymentAction.fromMap(Map<String, dynamic> map) {
    return PendingPaymentAction(
      id: map['id'] as String,
      scheduleId: map['schedule_id'] as String,
      title: map['title'] as String,
      amount: (map['amount'] as num).toDouble(),
      categoryId: map['category_id'] as String,
      accountId: map['account_id'] as String,
      frequency: map['frequency'] as String,
      dueDate: DateTime.parse(map['due_date'] as String),
      status: (map['status'] as String?) ?? 'PENDING',
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
