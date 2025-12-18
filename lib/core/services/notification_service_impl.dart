import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'i_notification_service.dart';


/// A simple data class for the in-app event stream.
class InAppNotification {
  final String eventType;
  final int? taskId;
  InAppNotification({required this.eventType, this.taskId});
}

/// A concrete implementation of [INotificationService] that uses the
/// `flutter_local_notifications` package to manage system notifications.
class NotificationServiceImpl implements INotificationService {
  final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin =
  FlutterLocalNotificationsPlugin();

  /// A unique ID for the persistent notification.
  static const int _persistentNotificationId = 0;

  // Define the channel as a top-level constant.
  static const AndroidNotificationChannel _androidChannel = AndroidNotificationChannel(
    'stay_on_task_high_priority', // id
    'Stay On Task Notifications', // title
    description: 'Notifications for tasks, reminders, and focus sessions.', // description
    importance: Importance.max,
  );

  /// A dedicated channel for the persistent notification.
  /// Using a lower importance ensures it is less intrusive.
  static const AndroidNotificationChannel _persistentChannel =
  AndroidNotificationChannel(
    'stay_on_task_persistent', // id
    'App Status', // title
    description: 'A notification that shows when the app is in the background.',
    importance: Importance.low, // Use low importance for persistent notifications.
  );


  // A stream to broadcast notifications that fire while the app is in the foreground.
  final StreamController<InAppNotification> _inAppNotificationStreamController = StreamController.broadcast();

  @override
  Stream<InAppNotification> get inAppNotificationStream => _inAppNotificationStreamController.stream;

  @override
  Future<void> initialize() async {
    // 1. Initialize timezone data, which is required for scheduling.
    tz.initializeTimeZones();
    final TimezoneInfo currentTimeZone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(currentTimeZone.identifier));

    // Create an instance of the Android-specific plugin.
    final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
    _flutterLocalNotificationsPlugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    // ADDED: Create the notification channel on the native side.
    await androidImplementation?.createNotificationChannel(_androidChannel);

    // 2. Define platform-specific initialization settings.
    const AndroidInitializationSettings initializationSettingsAndroid =
    AndroidInitializationSettings('@mipmap/ic_launcher'); // Your app icon

    // CORRECTED: We configure iOS to NOT request permissions automatically.
    // The permission_handler package will manage all permission requests.
    final DarwinInitializationSettings initializationSettingsIOS =
    DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    final InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    // 3. Initialize the plugin with the settings.
    await _flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      // This callback is triggered when a notification is tapped while the app is running.
      onDidReceiveNotificationResponse: _handleNotificationResponse,
    );
  }

  // The implementation for requesting permissions.
  @override
  Future<bool> requestPermissions() async {
    // On iOS, the initial prompt is shown automatically by the plugin's
    // initialize method if not yet determined. For Android, we must be explicit.
    if (Platform.isAndroid) {
      // Request both standard notifications and the permission to schedule exact alarms.
      Map<Permission, PermissionStatus> statuses = await [
        Permission.notification,      // For showing notifications (Android 13+)
        Permission.scheduleExactAlarm, // For using exact alarms (Android 12+)
      ].request();

      bool allGranted = statuses[Permission.notification]!.isGranted &&
          statuses[Permission.scheduleExactAlarm]!.isGranted;

      if (allGranted) {
        print("All necessary Android notification permissions granted.");
      } else {
        print("One or more Android notification permissions were denied.");
      }
      return allGranted;
    }
    // TODO: Implement iOS-specific permission handling.
    return false;
  }

  // Implementation for the simple notification.
  @override
  Future<void> showSimpleNotification({required String title, required String body}) async {
    //await Future.delayed(Duration(seconds: 5));
    // This uses the same robust channel and details as the scheduled notifications.
    final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      _androidChannel.id,
      _androidChannel.name,
      channelDescription: _androidChannel.description,
      importance: Importance.max,
      priority: Priority.high,
    );
    final NotificationDetails notificationDetails = NotificationDetails(android: androidDetails);

    await _flutterLocalNotificationsPlugin.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000), // A semi-unique ID
      title,
      body,
      notificationDetails,
    );
  }

  // Test for scheduling a notification
  @override
  Future<void> scheduleTestNotification({required String title, required String body, required int hour, required int minute, required int seconds}) async {
    // Get the current date/time in device's local timezone
    final now = tz. TZDateTime. now(tz. local);

    // Create a date/time for today at the specified hour/min
    var scheduledDate = tz.TZDateTime (
      tz. local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
      seconds,
    );

    // Validate: if time has passed, schedule for next day
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }

    bool alarmPermissionGranted =  await _checkAndRequestExactAlarmPermission();
    print("Is alarm permission granted? : " + alarmPermissionGranted.toString());
    bool notificationPermissionGranted = await _requestNotificationPermission();
    print("Is notification permission granted? : " + notificationPermissionGranted.toString());
    debugNotificationStatus();

    // 3. CORRECTED: Create proper NotificationDetails with the channel ID.
    final NotificationDetails notificationDetails = NotificationDetails(
      android: AndroidNotificationDetails(
        _androidChannel.id,
        _androidChannel.name,
        channelDescription: _androidChannel.description,
        importance: Importance.max,
        priority: Priority.high,
      ),
    );

    // Schedule the notification
    await _flutterLocalNotificationsPlugin.zonedSchedule(
      2, // Change to actual ID?
      title,
      body,
      scheduledDate,
      notificationDetails,

      // iOS specific: Use exact time specified (vs relative time)
      //     uiLocalNotificationDateInterpretation:
      //     UILocalNotificationDateInterpretation.absoluteTime,

      // Android specific: Allow notification while device is in low-power mode
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,

    );

    print("Test Notification scheduled.");
  }

  Future<bool> _checkAndRequestExactAlarmPermission() async {
    final androidPlugin = _flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

    final bool? canSchedule = await androidPlugin?.canScheduleExactNotifications();

    if (canSchedule == false) {
      // Request permission - opens system settings
      await androidPlugin?.requestExactAlarmsPermission();
      return false;
    }

    return canSchedule ?? false;
  }

  /// This is a single, unified handler for notification responses.
  void _handleNotificationResponse(NotificationResponse response) {
    // Check if the app is currently running in the foreground.
    // A simple way is to check if there's an active window.
    // Note: This is a heuristic. A more robust solution might involve a lifecycle listener.
    final bool isAppInForeground = WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

    if (response.payload != null) {
      final payloadData = jsonDecode(response.payload!);
      final notification = InAppNotification(
        eventType: payloadData['event_type'],
        taskId: payloadData['task_id'],
      );

      if (isAppInForeground) {
        // If the app is in the foreground, treat this as an in-app event.
        print("Notification triggered in foreground. Broadcasting to in-app stream.");
        _inAppNotificationStreamController.add(notification);
      } else {
        // If the app was in the background, this was a user tap.
        // TODO: Implement routing logic to open the correct page.
        print("Notification tapped from background. Routing needed for ${notification.eventType}.");
      }
    }
  }

  Future<bool> _requestNotificationPermission() async {
    final androidPlugin = _flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

    final bool? granted = await androidPlugin?.requestNotificationsPermission();
    return granted ?? false;
  }

  @override
  Future<void> cancelNotification(int id) async {
    await _flutterLocalNotificationsPlugin.cancel(id);
  }

  @override
  Future<void> cancelAllNotifications() async {
    await _flutterLocalNotificationsPlugin.cancelAll();
  }

  Future<void> debugNotificationStatus() async {
    final androidPlugin = _flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

    print("========== NOTIFICATION DEBUG ==========");

    // 1. Check exact alarm permission
    final exactAlarms = await androidPlugin?.canScheduleExactNotifications();
    print("1. Exact Alarms Permitted: $exactAlarms");

    // 2. Check pending notifications
    final pending = await _flutterLocalNotificationsPlugin.pendingNotificationRequests();
    print("2. Pending Notifications: ${pending.length}");
    for (var notification in pending) {
      print("   - ID: ${notification.id}, Title: ${notification.title}");
    }

    // 3. Check current timezone
    print("3. Current Timezone: ${tz.local}");
    print("4. Current Time: ${tz.TZDateTime.now(tz.local)}");

    print("=========================================");
  }

  @override
  Future<void> showPersistentNotification() async {
    final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      _persistentChannel.id,
      _persistentChannel.name,
      channelDescription: _persistentChannel.description,
      importance: Importance.low,
      priority: Priority.low,
      ongoing: true,      // Makes the notification non-dismissible.
      autoCancel: false,  // Ensures the notification stays after being tapped.
    );
    final NotificationDetails notificationDetails =
    NotificationDetails(android: androidDetails);

    await _flutterLocalNotificationsPlugin.show(
      _persistentNotificationId, // Use the dedicated ID.
      'Stay on Task is running',
      'Tap to return to the app',
      notificationDetails,
    );
  }

  @override
  Future<void> hidePersistentNotification() async {
    await _flutterLocalNotificationsPlugin.cancel(_persistentNotificationId);
  }

}