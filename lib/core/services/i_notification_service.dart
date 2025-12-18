import 'notification_service_impl.dart';

/// Defines the abstract contract for a service that manages persistent,
/// system-level notifications.
abstract class INotificationService {
  /// Initializes the notification service.
  ///
  /// This must be called once when the app starts. It sets up the necessary
  /// platform-specific configurations and requests notification permissions.
  Future<void> initialize();

  /// Explicitly requests all necessary notification-related permissions.
  /// Returns true if all required permissions were granted.
  Future<bool> requestPermissions();

  /// Shows a simple, immediate notification.
  Future<void> showSimpleNotification({required String title, required String body});

  /// Schedule a simple notification.
  Future<void> scheduleTestNotification({required String title, required String body, required int hour, required int minute, required int seconds});

  /// Cancels a specific scheduled notification by its ID.
  Future<void> cancelNotification(int id);

  /// Cancels all currently scheduled notifications.
  Future<void> cancelAllNotifications();

  /// A stream that emits events when a notification is triggered while the
  /// app is in the foreground.
  Stream<InAppNotification> get inAppNotificationStream;

  /// Shows a persistent notification to indicate the app is running
  /// in the background.
  Future<void> showPersistentNotification();

  /// Hides the persistent background notification.
  Future<void> hidePersistentNotification();
}
