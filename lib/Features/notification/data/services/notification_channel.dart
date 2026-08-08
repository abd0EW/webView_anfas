import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationChannels {
  static const offers = AndroidNotificationChannel(
    'offers_channel',
    'Offers',
    description: 'Notifications for new offers',
    importance: Importance.high,
  );

  static const admin = AndroidNotificationChannel(
    'admin_channel',
    'Admin',
    description: 'Notifications for administrators',
    importance: Importance.high,
  );
}
