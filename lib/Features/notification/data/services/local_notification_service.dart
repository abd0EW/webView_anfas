import 'package:flutter_application_1/Features/notification/data/services/notification_channel.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class LocalNotificationService {
  LocalNotificationService({required this.localNotificationsPlugin});
  final FlutterLocalNotificationsPlugin localNotificationsPlugin;

  Future<void> initLocalNotification() async {
    final android = const AndroidInitializationSettings("@mipmap/ic_launcher");
    final drawn = const DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    await localNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(NotificationChannels.offers);
    await localNotificationsPlugin.initialize(
      settings: InitializationSettings(android: android, iOS: drawn),
    );
  }
}
