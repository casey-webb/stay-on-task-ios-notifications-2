import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/services/i_notification_service.dart';
import 'core/services/notification_service_impl.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Create an instance of the notification service.
  final INotificationService notificationService = NotificationServiceImpl();
  // Initialize the service.
  await notificationService.initialize();

  runApp(
    Provider<INotificationService>(
      create: (_) => notificationService,
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    // Register this class as a lifecycle observer.
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    // Unregister the observer when the widget is disposed.
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    final notificationService = context.read<INotificationService>();

    // Show the persistent notification when the app is backgrounded or paused.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      notificationService.showPersistentNotification();
    }
    // Hide the notification when the app is resumed.
    else if (state == AppLifecycleState.resumed) {
      notificationService.hidePersistentNotification();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(
          title: const Text('Notification Test'),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue.shade700,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  final notificationService =
                  context.read<INotificationService>();
                  notificationService.showSimpleNotification(
                    title: 'Simple Notification',
                    body: 'This is an immediate notification',
                  );
                },
                child: const Text('Show Simple Notification'),
              ),
              const SizedBox(height: 40),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange.shade900,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  final notificationService = context.read<INotificationService>();
                  // Request permissions
                  await notificationService.requestPermissions();
                  // Schedule a test notification for 10 seconds from now.
                  final now = DateTime.now().add(const Duration(seconds: 10));
                  await notificationService.scheduleTestNotification(
                    title: 'Scheduled Notification',
                    body: 'This is a scheduled notification.',
                    hour: now.hour,
                    minute: now.minute,
                    seconds: now.second,
                  );
                  print('Test notification scheduled for 10 seconds from now.');
                },
                child: const Text('Schedule Test Notification'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}