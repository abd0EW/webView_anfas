import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';

class TokenService {
  TokenService({required this.firebaseMessaging});
  final FirebaseMessaging firebaseMessaging;

  Future<String?> getToken() async {
    return await firebaseMessaging.getToken();
  }

  Stream<String> getTokenRefresh() {
    return FirebaseMessaging.instance.onTokenRefresh;
  }

  Future<void> deleteToken() async {
    return await firebaseMessaging.deleteToken();
  }
}
