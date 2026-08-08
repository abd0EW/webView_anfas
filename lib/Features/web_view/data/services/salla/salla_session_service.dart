import 'package:flutter/foundation.dart';
import 'package:flutter_application_1/Features/web_view/data/services/jwt/get_customer_id_format_jwt.dart';
import 'package:flutter_application_1/Features/web_view/data/services/salla/decode_java_s.dart';
import 'package:webview_flutter/webview_flutter.dart';

class SallaSessionService {
  SallaSessionService({
    required this.webViewController,
    required this.decodeJavaScript,
    required this.jwtService
  });

  final WebViewController webViewController;
  final DecodeJavaS decodeJavaScript;
  final JwtService jwtService;

  Future<String?> inspectSallaSession() async {
    try {
      final Object result =
          await webViewController.runJavaScriptReturningResult(
        '''
        // JavaScript...
        ''',
      );

      final dynamic sessionData =
          decodeJavaScript.decodeJavaScriptResult(result);

      if (sessionData is! Map) {
        debugPrint('Salla session result is invalid.');
        return null;
      }

      final Map<String, dynamic> sessionMap =
          Map<String, dynamic>.from(sessionData);

      final String? customerId =
          jwtService.extractCustomerId(sessionMap);

      if (customerId == null || customerId.trim().isEmpty) {
        debugPrint('Customer ID not found.');
        return null;
      }

      debugPrint(
        'Customer ID extracted: ${customerId.trim()}',
      );

      return customerId.trim();
    } catch (e, stackTrace) {
      debugPrint('Salla session error: $e');
      debugPrintStack(stackTrace: stackTrace);
      return null;
    }
  }
}