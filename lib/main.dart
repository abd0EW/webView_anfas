import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/Features/notification/data/services/local_notification_service.dart';
import 'package:flutter_application_1/Features/notification/data/services/notification_listener_display.dart';
import 'package:flutter_application_1/Features/notification/data/services/notification_services.dart';
import 'package:flutter_application_1/Features/notification/data/services/notifiction_display.dart';
import 'package:flutter_application_1/Features/notification/data/services/permission_service.dart';
import 'package:flutter_application_1/Features/notification/data/services/token_service.dart';
import 'package:flutter_application_1/Features/web_view/presentition/view/webview_page.dart';
import 'package:flutter_application_1/firebase_options.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: 'https://ffotudbwucfsihrmxtal.supabase.co',
    anonKey: 'sb_publishable_nbvSA09mz68k35UrxXTueg_sjqlVs2M',
  );

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final messaging = FirebaseMessaging.instance;
  final localNotifications = FlutterLocalNotificationsPlugin();

  final permissionService = PermissionService(messaging: messaging);

  final localNotificationService = LocalNotificationService(
    localNotificationsPlugin: localNotifications,
  );

  final notificationDisplay = NotifictionDisplay(
    localNotifications: localNotifications,
  );

  final notificationListener = NotificationListenerDisplay(
    notifictionDisplay: notificationDisplay,
  );

  final tokenService = TokenService(firebaseMessaging: messaging);

  final notificationServices = NotificationServices(
    firebaseMessaging: messaging,
    notificationListenerDisplay: notificationListener,
    token: tokenService,
    permissionService: permissionService,
    localNotificationService: localNotificationService,
  );

  await notificationServices.init();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: const WebviewPage(),
    );
  }
}
