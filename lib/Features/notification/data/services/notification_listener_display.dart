import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_application_1/Features/notification/data/services/notifiction_display.dart';

class NotificationListenerDisplay {
  NotifictionDisplay notifictionDisplay;

  NotificationListenerDisplay({required this.notifictionDisplay});
  Future<void> notificationListenerDisplay() async {
    FirebaseMessaging.onMessage.listen((message) async {
      await notifictionDisplay.notifictionDisplay(message);
    });
    FirebaseMessaging.onMessageOpenedApp.listen((message) {});
  }
}
