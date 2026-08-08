import 'dart:convert';

class DecodeJavaS {
  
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

}