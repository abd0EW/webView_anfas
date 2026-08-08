import 'dart:convert';

import 'package:flutter/foundation.dart';

class JwtService {
  bool isValidCustomerId(dynamic value) {
    if (value == null) return false;

    final String text = value.toString().trim();

    return text.isNotEmpty && RegExp(r'^\d+$').hasMatch(text);
  }

  String? getCustomerIdFromJwt(String token) {
    try {
      final parts = token.split('.');

      if (parts.length != 3) {
        return null;
      }

      final payload = decodePayload(parts[1]);

      if (payload == null) {
        return null;
      }

      debugPrint('JWT payload keys: ${payload.keys.toList()}');

      final String? customerId = extractCustomerId(payload);

      if (customerId != null) {
        debugPrint('Customer ID found in JWT');
      }

      return customerId;
    } catch (e) {
      debugPrint('JWT decode failed: $e');
      return null;
    }
  }

  Map<String, dynamic>? decodePayload(String payload) {
    try {
      final normalized = base64Url.normalize(payload);

      final json = utf8.decode(base64Url.decode(normalized));

      final decoded = jsonDecode(json);

      if (decoded is! Map) {
        return null;
      }

      return Map<String, dynamic>.from(decoded);
    } catch (_) {
      return null;
    }
  }

  String? extractCustomerId(Map<String, dynamic> payload) {
    final dynamic sub = payload['sub'];

    if (isValidCustomerId(sub)) {
      return sub.toString();
    }

    final dynamic customerId = payload['customer_id'] ?? payload['customerId'];

    if (isValidCustomerId(customerId)) {
      return customerId.toString();
    }

    final dynamic customer = payload['customer'];

    if (customer is Map && isValidCustomerId(customer['id'])) {
      return customer['id'].toString();
    }

    return null;
  }
}
