import 'dart:convert';

import 'package:flutter_application_1/Features/web_view/data/services/jwt/get_customer_id_format_jwt.dart';



class CustomerIdExtractor {
  CustomerIdExtractor({
 
    required this.jwtService,
  });


  final JwtService jwtService;

  String? extractCustomerId(Map<String, dynamic> sessionData) {
    // 1. Try to find customer id directly.
    final String? customerId =
        jwtService.extractCustomerId(sessionData);

    if (customerId != null) {
      return customerId;
    }

    // 2. Collect all string values.
    final List<String> values = [];

    collectStrings(sessionData, values);

    // 3. Search inside every string.
    for (final value in values) {
      final String? result = _extractCustomerIdFromString(value);

      if (result != null) {
        return result;
      }
    }

    return null;
  }

  String? _extractCustomerIdFromString(String value) {
    // Search JWT tokens.
    for (final jwt in extractJwtTokens(value)) {
      final String? customerId =
          jwtService.getCustomerIdFromJwt(jwt);

      if (customerId != null) {
        return customerId;
      }
    }

    // Try parsing JSON.
    try {
      final decoded = jsonDecode(value);

      final String? customerId =
          jwtService.extractCustomerId(decoded);

      if (customerId != null) {
        return customerId;
      }

      final List<String> nestedValues = [];

      collectStrings(decoded, nestedValues);

      for (final nestedValue in nestedValues) {
        for (final jwt in extractJwtTokens(nestedValue)) {
          final String? customerId =
              jwtService.getCustomerIdFromJwt(jwt);

          if (customerId != null) {
            return customerId;
          }
        }
      }
    } catch (_) {}

    return null;
  }

  List<String> extractJwtTokens(String value) {
    final RegExp jwtPattern = RegExp(
      r'eyJ[a-zA-Z0-9_-]*\.[a-zA-Z0-9_-]+\.[a-zA-Z0-9_-]+',
    );

    return jwtPattern
        .allMatches(value)
        .map((match) => match.group(0))
        .whereType<String>()
        .toList();
  }

  void collectStrings(dynamic value, List<String> output) {
    if (value is String) {
      if (value.trim().isNotEmpty) {
        output.add(value);
      }
      return;
    }

    if (value is Map) {
      for (final nestedValue in value.values) {
        collectStrings(nestedValue, output);
      }
      return;
    }

    if (value is List) {
      for (final nestedValue in value) {
        collectStrings(nestedValue, output);
      }
    }
  }
}