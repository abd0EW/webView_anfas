import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:webview_flutter/webview_flutter.dart';

class Repologin {
  Repologin(this.webViewController, {required this.localNotificationsPlugin});

  final WebViewController webViewController;

  String? _customerId;
  String? _fcmToken;
  String? _lastRegisteredPair;

  bool _isRegisteringDevice = false;
  final FlutterLocalNotificationsPlugin localNotificationsPlugin;
  StreamSubscription<String>? _tokenRefreshSubscription;

  Future<void> initialize() async {
    await initializeFirebaseMessaging();
  }

  Future<void> initializeFirebaseMessaging() async {
    try {
      // 1. طلب الصلاحيات من المستخدم
      final NotificationSettings settings = await FirebaseMessaging.instance
          .requestPermission(alert: true, badge: true, sound: true);

      debugPrint(
        'Notification permission: '
        '${settings.authorizationStatus}',
      );

      // 2. تهيئة مكتبة الإشعارات المحلية وتحديد الأيقونة

      // 3. ضبط أسلوب عرض الإشعار في الـ Foreground لنظام iOS
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
            alert: true,
            badge: true,
            sound: true,
          );

      // 4. جلب التوكن وتسجيل الجهاز
      final String? token = await FirebaseMessaging.instance.getToken();

      if (token != null && token.trim().isNotEmpty) {
        _fcmToken = token.trim();

        debugPrint('FCM token received: ${maskToken(_fcmToken!)}');

        await registerDeviceIfReady();
      }

      // 5. استقبال الإشعارات والتطبيق مفتوح (Foreground)
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {});

      // 6. استماع لتحديث التوكن (onTokenRefresh)
      await _tokenRefreshSubscription?.cancel();

      _tokenRefreshSubscription = FirebaseMessaging.instance.onTokenRefresh
          .listen(
            (String newToken) async {
              final String cleanToken = newToken.trim();

              if (cleanToken.isEmpty) {
                return;
              }

              _fcmToken = cleanToken;

              // نسمح بتسجيل التوكن الجديد
              _lastRegisteredPair = null;

              debugPrint('FCM token refreshed: ${maskToken(cleanToken)}');

              await registerDeviceIfReady();
            },
            onError: (Object error) {
              debugPrint('FCM token refresh error: $error');
            },
          );
    } catch (error, stackTrace) {
      debugPrint('Firebase Messaging error: $error');

      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> forceRefreshFcmToken() async {
    try {
      debugPrint('========== FORCE FCM TOKEN REFRESH START ==========');

      final FirebaseMessaging messaging = FirebaseMessaging.instance;

      await messaging.deleteToken();

      debugPrint('Old local FCM token deleted');

      await Future<void>.delayed(const Duration(seconds: 2));

      final String? newToken = await messaging.getToken();

      if (newToken == null || newToken.trim().isEmpty) {
        debugPrint('Failed to generate new FCM token');

        return;
      }

      _fcmToken = newToken.trim();
      _lastRegisteredPair = null;

      debugPrint(
        'New FCM token generated: '
        '${maskToken(_fcmToken!)}',
      );

      await registerDeviceIfReady();

      debugPrint('========== FORCE FCM TOKEN REFRESH END ==========');
    } catch (error, stackTrace) {
      debugPrint('Force FCM token refresh error: $error');

      debugPrintStack(stackTrace: stackTrace);
    }
  }

  String? extractCustomerIdFromJwtSession(dynamic rawSessionValue) {
    try {
      if (rawSessionValue == null) {
        return null;
      }

      String value = rawSessionValue.toString().trim();

      if (value.isEmpty || value == 'null') {
        return null;
      }

      try {
        final dynamic decodedValue = jsonDecode(value);

        if (decodedValue is Map) {
          final dynamic directCustomerId =
              decodedValue['customer_id'] ??
              decodedValue['customerId'] ??
              decodedValue['sub'];

          if (directCustomerId != null) {
            return directCustomerId.toString().trim();
          }

          final dynamic token =
              decodedValue['token'] ??
              decodedValue['access_token'] ??
              decodedValue['accessToken'] ??
              decodedValue['jwt'];

          if (token != null) {
            value = token.toString().trim();
          }
        }
      } catch (_) {
        // القيمة قد تكون JWT مباشرة.
      }

      value = value
          .replaceFirst(RegExp(r'^Bearer\s+', caseSensitive: false), '')
          .trim();

      final List<String> parts = value.split('.');

      if (parts.length != 3) {
        return null;
      }

      final String decodedPayload = utf8.decode(
        base64Url.decode(base64Url.normalize(parts[1])),
      );

      final dynamic payload = jsonDecode(decodedPayload);

      if (payload is! Map) {
        return null;
      }

      final dynamic customerId =
          payload['sub'] ?? payload['customer_id'] ?? payload['customerId'];

      return customerId?.toString().trim();
    } catch (error, stackTrace) {
      debugPrint('JWT customer ID error: $error');

      debugPrintStack(stackTrace: stackTrace);

      return null;
    }
  }

  String? extractCustomerIdFromCookies(String cookies) {
    try {
      if (cookies.trim().isEmpty) {
        return null;
      }

      for (final String cookie in cookies.split(';')) {
        final String cleanCookie = cookie.trim();

        const String cookieName = '__eventn_id_usr=';

        if (!cleanCookie.startsWith(cookieName)) {
          continue;
        }

        final String encodedValue = cleanCookie.substring(cookieName.length);

        if (encodedValue.isEmpty || encodedValue == 'null') {
          return null;
        }

        final String decodedValue = Uri.decodeComponent(encodedValue);

        final dynamic decodedData = jsonDecode(decodedValue);

        if (decodedData is! Map) {
          return null;
        }

        final dynamic customerId = decodedData['id'];

        if (customerId == null) {
          return null;
        }

        final String result = customerId.toString().trim();

        return result.isEmpty ? null : result;
      }

      return null;
    } catch (error, stackTrace) {
      debugPrint('Cookie customer ID error: $error');

      debugPrintStack(stackTrace: stackTrace);

      return null;
    }
  }

  String? extractCustomerIdFromSession(Map<String, dynamic> sessionMap) {
    // ============================================================
    // 1. USER - المصدر الأساسي
    // ============================================================

    final dynamic rawUser = sessionMap['user'];

    debugPrint('Trying to extract customer ID from Salla user...');

    if (rawUser != null) {
      try {
        dynamic userData = rawUser;

        // لو جاي String JSON
        if (userData is String) {
          final String cleanUser = userData.trim();

          if (cleanUser.isNotEmpty) {
            userData = jsonDecode(cleanUser);
          }
        }

        if (userData is Map) {
          final dynamic userId = userData['id'];

          if (isValidCustomerId(userId)) {
            final String customerId = userId.toString().trim();

            debugPrint(
              'Customer ID extracted from Salla user: '
              '$customerId',
            );

            return customerId;
          }
        }
      } catch (error) {
        debugPrint(
          'Failed to extract customer ID from Salla user: '
          '$error',
        );
      }
    }

    // ============================================================
    // 2. COOKIE - fallback
    // ============================================================

    final String cookies = sessionMap['cookies']?.toString() ?? '';

    final String? cookieCustomerId = extractCustomerIdFromCookies(cookies);

    if (cookieCustomerId != null && cookieCustomerId.isNotEmpty) {
      debugPrint(
        'Customer ID extracted from cookie: '
        '$cookieCustomerId',
      );

      return cookieCustomerId;
    }

    // ============================================================
    // 3. JWT - fallback
    // ============================================================

    final String? sessionCustomerId = extractCustomerIdFromJwtSession(
      sessionMap['sessionValue'],
    );

    if (sessionCustomerId != null && sessionCustomerId.isNotEmpty) {
      debugPrint(
        'Customer ID extracted from JWT session: '
        '$sessionCustomerId',
      );

      return sessionCustomerId;
    }

    // ============================================================
    // 4. TOKEN JWT - fallback
    // ============================================================

    final dynamic rawToken = sessionMap['token'];

    if (rawToken is String && rawToken.trim().isNotEmpty) {
      final String? tokenCustomerId = getCustomerIdFromJwt(rawToken.trim());

      if (tokenCustomerId != null && tokenCustomerId.isNotEmpty) {
        debugPrint(
          'Customer ID extracted from Salla token: '
          '$tokenCustomerId',
        );

        return tokenCustomerId;
      }
    }

    debugPrint('Customer ID could not be extracted from Salla session');

    return null;
  }

  Future<void> inspectSallaSession() async {
    try {
      final Uri? currentUri = await webViewController.currentUrl().then(
        (String? url) => url == null ? null : Uri.tryParse(url),
      );

      final bool isStoreDomain =
          currentUri?.host == 'anfas-aloud.com' ||
          currentUri?.host == 'www.anfas-aloud.com';

      if (!isStoreDomain) {
        debugPrint(
          'تم تخطي فحص الجلسة خارج المتجر: '
          '${currentUri?.host ?? "unknown"}',
        );

        return;
      }

      debugPrint('========== INSPECT SALLA SESSION START ==========');

      final Object result = await webViewController
          .runJavaScriptReturningResult('''
(() => {
  const localStorageData = {};
  const sessionStorageData = {};

  for (
    let index = 0;
    index < localStorage.length;
    index++
  ) {
    const key = localStorage.key(index);

    if (key) {
      localStorageData[key] =
          localStorage.getItem(key);
    }
  }

  for (
    let index = 0;
    index < sessionStorage.length;
    index++
  ) {
    const key = sessionStorage.key(index);

    if (key) {
      sessionStorageData[key] =
          sessionStorage.getItem(key);
    }
  }

  const sessionKey =
      Object.keys(localStorageData).find(
        key => key.startsWith('s-session-id_')
      );

  return JSON.stringify({
    url: window.location.href,
    origin: window.location.origin,

    sessionKey: sessionKey ?? null,

    sessionValue: sessionKey
        ? localStorageData[sessionKey]
        : null,

    token: localStorage.getItem('token'),

    user: localStorage.getItem('user'),

    cookies: document.cookie,

    localStorage: localStorageData,

    sessionStorage: sessionStorageData
  });
})();
''');

      final dynamic decodedResult = decodeJavaScriptResult(result);

      if (decodedResult is! Map) {
        debugPrint('Salla session result ليس Map صالحًا');

        return;
      }

      final Map<String, dynamic> sessionMap = Map<String, dynamic>.from(
        decodedResult,
      );

      // ============================================================
      // URL
      // ============================================================

      debugPrint('Current URL: ${sessionMap['url']}');

      debugPrint('Origin: ${sessionMap['origin']}');

      // ============================================================
      // SALLA SESSION
      // ============================================================

      debugPrint(
        'Salla session key: '
        '${sessionMap['sessionKey']}',
      );

      debugPrint(
        'Salla session value: '
        '${sessionMap['sessionValue']}',
      );

      // ============================================================
      // TOKEN
      // ============================================================

      final dynamic token = sessionMap['token'];

      if (token != null) {
        debugPrint('Salla token موجود: true');

        debugPrint(
          'Salla token length: '
          '${token.toString().length}',
        );

        // مهم:
        // لا نطبع التوكن كامل في production
        debugPrint(
          'Salla token preview: '
          '${token.toString().length > 30 ? '${token.toString().substring(0, 30)}...' : token}',
        );
      } else {
        debugPrint('Salla token موجود: false');
      }

      // ============================================================
      // USER
      // ============================================================

      final dynamic user = sessionMap['user'];

      if (user != null) {
        debugPrint('Salla user موجود: true');

        debugPrint('Salla user value: $user');
      } else {
        debugPrint('Salla user موجود: false');
      }

      // ============================================================
      // LOCAL STORAGE
      // ============================================================

      final dynamic localStorageData = sessionMap['localStorage'];

      final dynamic sessionStorageData = sessionMap['sessionStorage'];

      if (localStorageData is Map) {
        debugPrint(
          'LocalStorage keys: '
          '${localStorageData.keys.toList()}',
        );
      }

      if (sessionStorageData is Map) {
        debugPrint(
          'SessionStorage keys: '
          '${sessionStorageData.keys.toList()}',
        );
      }

      // ============================================================
      // CUSTOMER ID
      // ============================================================

      final String? customerId = extractCustomerIdFromSession(sessionMap);

      if (customerId == null || customerId.trim().isEmpty) {
        debugPrint('Customer ID لم يتم العثور عليه');

        debugPrint('========== INSPECT SALLA SESSION END ==========');

        return;
      }

      final String cleanCustomerId = customerId.trim();

      // ============================================================
      // CUSTOMER CHANGE
      // ============================================================

      if (_customerId != cleanCustomerId) {
        debugPrint(
          'Customer changed from '
          '${_customerId ?? "null"} '
          'to $cleanCustomerId',
        );

        _customerId = cleanCustomerId;

        _lastRegisteredPair = null;
      }

      // ============================================================
      // SUCCESS
      // ============================================================

      debugPrint(
        'Customer ID extracted successfully: '
        '$_customerId',
      );

      // ============================================================
      // REGISTER DEVICE
      // ============================================================

      await registerDeviceIfReady();

      debugPrint('========== INSPECT SALLA SESSION END ==========');
    } catch (error, stackTrace) {
      debugPrint('Salla session error: $error');

      debugPrintStack(stackTrace: stackTrace);
    }
  }

  dynamic decodeJavaScriptResult(Object result) {
    dynamic value = result;

    for (int attempt = 0; attempt < 3; attempt++) {
      if (value is! String) {
        break;
      }

      final String cleanValue = value.trim();

      if (cleanValue.isEmpty ||
          cleanValue == 'null' ||
          cleanValue == 'undefined') {
        return null;
      }

      try {
        value = jsonDecode(cleanValue);
      } catch (_) {
        break;
      }
    }

    return value;
  }

  String? findCustomerIdRecursively(dynamic value) {
    if (value is Map) {
      final Map<dynamic, dynamic> map = value;

      const List<String> customerIdKeys = [
        'customer_id',
        'customerId',
        'customer-id',
      ];

      for (final String key in customerIdKeys) {
        final dynamic foundValue = map[key];

        if (isValidCustomerId(foundValue)) {
          return foundValue.toString();
        }
      }

      final dynamic customer = map['customer'];

      if (customer is Map) {
        final dynamic customerId = customer['id'];

        if (isValidCustomerId(customerId)) {
          return customerId.toString();
        }
      }

      for (final dynamic nestedValue in map.values) {
        final String? foundCustomerId = findCustomerIdRecursively(nestedValue);

        if (foundCustomerId != null) {
          return foundCustomerId;
        }
      }
    }

    if (value is List) {
      for (final dynamic item in value) {
        final String? foundCustomerId = findCustomerIdRecursively(item);

        if (foundCustomerId != null) {
          return foundCustomerId;
        }
      }
    }

    if (value is String) {
      try {
        final dynamic decoded = jsonDecode(value);

        return findCustomerIdRecursively(decoded);
      } catch (_) {
        return null;
      }
    }

    return null;
  }

  bool isValidCustomerId(dynamic value) {
    if (value == null) {
      return false;
    }

    final String text = value.toString().trim();

    if (text.isEmpty) {
      return false;
    }

    return RegExp(r'^\d+$').hasMatch(text);
  }

  void collectStringsRecursively(dynamic value, List<String> output) {
    if (value is String) {
      if (value.trim().isNotEmpty) {
        output.add(value);
      }

      return;
    }

    if (value is Map) {
      for (final dynamic nestedValue in value.values) {
        collectStringsRecursively(nestedValue, output);
      }

      return;
    }

    if (value is List) {
      for (final dynamic nestedValue in value) {
        collectStringsRecursively(nestedValue, output);
      }
    }
  }

  List<String> extractJwtTokens(String value) {
    final RegExp jwtPattern = RegExp(
      r'eyJ[a-zA-Z0-9_-]*\.[a-zA-Z0-9_-]+\.[a-zA-Z0-9_-]+',
    );

    return jwtPattern
        .allMatches(value)
        .map((RegExpMatch match) => match.group(0))
        .whereType<String>()
        .toList();
  }

  String? getCustomerIdFromJwt(String token) {
    try {
      final List<String> parts = token.split('.');

      if (parts.length != 3) {
        return null;
      }

      final String normalizedPayload = base64Url.normalize(parts[1]);

      final String payloadText = utf8.decode(
        base64Url.decode(normalizedPayload),
      );

      final dynamic payload = jsonDecode(payloadText);

      if (payload is! Map) {
        return null;
      }

      final Map<String, dynamic> payloadMap = Map<String, dynamic>.from(
        payload,
      );

      debugPrint(
        'JWT payload keys: '
        '${payloadMap.keys.toList()}',
      );

      final dynamic subject = payloadMap['sub'];

      if (isValidCustomerId(subject)) {
        debugPrint('Customer ID found in JWT sub');

        return subject.toString();
      }

      final dynamic customerId =
          payloadMap['customer_id'] ?? payloadMap['customerId'];

      if (isValidCustomerId(customerId)) {
        return customerId.toString();
      }

      final dynamic customer = payloadMap['customer'];

      if (customer is Map && isValidCustomerId(customer['id'])) {
        return customer['id'].toString();
      }

      return null;
    } catch (error) {
      debugPrint('JWT decode failed: $error');

      return null;
    }
  }

  Future<void> registerDeviceIfReady() async {
    final String? customerId = _customerId?.trim();

    final String? fcmToken = _fcmToken?.trim();

    debugPrint('========== REGISTER DEVICE CHECK ==========');

    debugPrint(
      'Customer ID available: '
      '${customerId != null && customerId.isNotEmpty}',
    );

    debugPrint(
      'FCM token available: '
      '${fcmToken != null && fcmToken.isNotEmpty}',
    );

    if (customerId == null || customerId.isEmpty) {
      debugPrint('لن يتم التسجيل: customer_id غير متوفر');

      return;
    }

    if (fcmToken == null || fcmToken.isEmpty) {
      debugPrint('لن يتم التسجيل: FCM token غير متوفر');

      return;
    }

    final String currentPair = '$customerId::$fcmToken';

    if (_lastRegisteredPair == currentPair) {
      debugPrint('نفس العميل والتوكن تم تسجيلهما سابقًا');

      return;
    }

    if (_isRegisteringDevice) {
      debugPrint('عملية تسجيل الجهاز جارية بالفعل');

      return;
    }

    _isRegisteringDevice = true;

    try {
      final Map<String, dynamic> requestBody = {
        'customer_id': customerId,
        'token': fcmToken,
      };

      debugPrint('========== REGISTER DEVICE START ==========');

      debugPrint(
        'Request customer_id: '
        '${requestBody['customer_id']}',
      );

      debugPrint(
        'Request token: '
        '${maskToken(requestBody['token'] as String)}',
      );

      debugPrint('Request keys: ${requestBody.keys.toList()}');

      final FunctionResponse response = await Supabase.instance.client.functions
          .invoke('register-device', body: requestBody);

      debugPrint(
        'Register-device status: '
        '${response.status}',
      );

      debugPrint(
        'Register-device response: '
        '${response.data}',
      );

      final dynamic responseData = response.data;

      final bool isSuccess =
          response.status >= 200 &&
          response.status < 300 &&
          responseData is Map &&
          responseData['success'] == true;

      if (!isSuccess) {
        debugPrint('فشل ربط العميل بالجهاز');

        return;
      }

      _lastRegisteredPair = currentPair;

      debugPrint('تم ربط العميل بالتوكن بنجاح');
    } catch (error, stackTrace) {
      debugPrint('Register device error: $error');

      debugPrintStack(stackTrace: stackTrace);
    } finally {
      _isRegisteringDevice = false;

      debugPrint('========== REGISTER DEVICE END ==========');
    }
  }

  String maskToken(String token) {
    if (token.length <= 12) {
      return '***';
    }

    return '${token.substring(0, 6)}...'
        '${token.substring(token.length - 6)}';
  }

  Future<void> dispose() async {
    await _tokenRefreshSubscription?.cancel();
  }
}
