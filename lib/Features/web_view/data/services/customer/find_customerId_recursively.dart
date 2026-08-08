import 'dart:convert';

import 'package:flutter_application_1/Features/web_view/data/services/jwt/get_customer_id_format_jwt.dart';

class CustomerIdExtractor {
  CustomerIdExtractor({
    required this.jwtService,
  });
JwtService jwtService;
  String? extractCustomerId(dynamic value) {
    if (value is Map) {
      const customerIdKeys = [
        'customer_id',
        'customerId',
        'customer-id',
      ];

      for (final key in customerIdKeys) {
        final customerId = value[key];

        if (jwtService.isValidCustomerId(customerId)) {
          return customerId.toString();
        }
      }

      final customer = value['customer'];

      if (customer is Map) {
        final customerId = customer['id'];

        if (jwtService.isValidCustomerId(customerId)) {
          return customerId.toString();
        }
      }

      for (final nestedValue in value.values) {
        final result = extractCustomerId(nestedValue);

        if (result != null) {
          return result;
        }
      }
    }

    if (value is List) {
      for (final item in value) {
        final result = extractCustomerId(item);

        if (result != null) {
          return result;
        }
      }
    }

    if (value is String) {
      try {
        final decoded = jsonDecode(value);

        return extractCustomerId(decoded);
      } catch (_) {
        return null;
      }
    }

    return null;
  }
}