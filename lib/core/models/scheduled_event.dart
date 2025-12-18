/// FILE: /lib/features/focus_mode/domain/models/scheduled_event.dart
///
/// DESCRIPTION: An in-memory model representing a single, schedulable event
/// within Focus Mode. This class is designed to be used with a PriorityQueue.

import 'package:flutter/foundation.dart';
import 'enums/scheduled_event_type.dart';

/// Represents a single event to be managed by the SchedulerService.
///
/// Implements [Comparable] to allow a [PriorityQueue] to automatically sort
/// events, first by their trigger time, and then by their priority.
class ScheduledEvent implements Comparable<ScheduledEvent> {
  /// The exact time the event should fire.
  final DateTime triggerTime;

  /// The type of event (e.g., Reminder, CheckIn).
  final ScheduledEventType eventType;

  /// The priority used for tie-breaking if trigger times are identical.
  /// A lower number indicates a higher priority.
  final int priority;

  /// The original time the event was scheduled for, preserved even if snoozed.
  /// Used as a final tie-breaker.
  final DateTime originalScheduledTime;

  /// An optional ID (e.g., taskId or reminderId) for verification or context.
  final int? associatedId;

  ScheduledEvent({
    required this.triggerTime,
    required this.eventType,
    required this.priority,
    required this.originalScheduledTime,
    this.associatedId,
  });

  @override
  int compareTo(ScheduledEvent other) {
    // 1. Compare by trigger time (earliest first).
    int timeComparison = triggerTime.compareTo(other.triggerTime);
    if (timeComparison != 0) {
      return timeComparison;
    }

    // 2. If trigger times are the same, compare by priority (lower is higher).
    int priorityComparison = priority.compareTo(other.priority);
    if (priorityComparison != 0) {
      return priorityComparison;
    }

    // 3. As a final tie-breaker, use the original scheduled time.
    return originalScheduledTime.compareTo(other.originalScheduledTime);
  }

  // It's good practice to override == and hashCode when implementing Comparable.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          other is ScheduledEvent &&
              runtimeType == other.runtimeType &&
              triggerTime == other.triggerTime &&
              eventType == other.eventType &&
              associatedId == other.associatedId;

  @override
  int get hashCode =>
      triggerTime.hashCode ^ eventType.hashCode ^ associatedId.hashCode;
}