import 'package:firebase_messaging/firebase_messaging.dart';

class PermissionService {
  PermissionService({required this.messaging});
  final FirebaseMessaging messaging;
  Future<void> requestPermission() async {
    await messaging.requestPermission(alert: true, badge: true, sound: true);
  }
}
