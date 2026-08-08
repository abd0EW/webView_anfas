import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_application_1/Features/notification/data/services/local_notification_service.dart';
import 'package:flutter_application_1/Features/notification/data/services/notification_listener_display.dart';
import 'package:flutter_application_1/Features/notification/data/services/permission_service.dart';
import 'package:flutter_application_1/Features/notification/data/services/token_service.dart';

class NotificationServices {
  NotificationServices({
    required this.localNotificationService,
    required this.notificationListenerDisplay,

    required this.permissionService,
    required this.token,
    required this.firebaseMessaging,
  });
  final LocalNotificationService localNotificationService;
  final NotificationListenerDisplay notificationListenerDisplay;
  final TokenService token;
  final PermissionService permissionService;

  ///
  final FirebaseMessaging firebaseMessaging;
  Future<void> init() async {
    await permissionService.requestPermission();
    await localNotificationService.initLocalNotification();
    await notificationListenerDisplay.notificationListenerDisplay();
  }

  Future<void> deleteToken() async {
    await token.deleteToken();
  }

  Future<String?> getToken() async {
    return await token.getToken();
  }

  Stream<String> getTokenRefresh() {
    return token.getTokenRefresh();
  }

  Future<String?> forceRefreshToken() async {
    debugPrint(
      '========== FORCE FCM TOKEN REFRESH START ==========');

    await deleteToken();

    debugPrint('Old local FCM token deleted');

    await Future<void>.delayed(
      const Duration(seconds: 2),
    );

    final String? newToken =
        await getToken();

    if (newToken == null ||
        newToken.trim().isEmpty) {
      debugPrint(
        'Failed to generate new FCM token',
      );

      return null;
    }

    debugPrint(
      'New FCM token generated',
    );

    return newToken.trim();
  }
}
