import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_application_1/Features/notification/data/services/notification_channel.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotifictionDisplay {
  final FlutterLocalNotificationsPlugin localNotifications;

  NotifictionDisplay({required this.localNotifications});
  Future<void> notifictionDisplay(RemoteMessage message) async {
    await localNotifications.show(
      id: 0,
      title: message.notification?.title,
      body: message.notification?.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          "channel",
          "offers",
          importance: Importance.max,
          priority: Priority.high,
          channelDescription: NotificationChannels.offers.description,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
    );
  }
}
