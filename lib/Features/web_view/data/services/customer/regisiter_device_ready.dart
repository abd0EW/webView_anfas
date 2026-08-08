
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RegisterDeviceService {
  RegisterDeviceService({
    required this.supabase,
  });

  final SupabaseClient supabase;

  bool _isRegisteringDevice = false;
  String? _lastRegisteredPair;

  Future<void> registerDevice({
    required String customerId,
    required String token,
  }) async {
    final String cleanCustomerId = customerId.trim();
    final String cleanToken = token.trim();

    debugPrint(
      '========== REGISTER DEVICE CHECK =========='
    );

    if (cleanCustomerId.isEmpty) {
      debugPrint(
        'لن يتم التسجيل: customer_id غير متوفر',
      );
      return;
    }

    if (cleanToken.isEmpty) {
      debugPrint(
        'لن يتم التسجيل: FCM token غير متوفر',
      );
      return;
    }

    final String currentPair =
        '$cleanCustomerId::$cleanToken';

    if (_lastRegisteredPair == currentPair) {
      debugPrint(
        'نفس العميل والتوكن تم تسجيلهما سابقًا',
      );
      return;
    }

    if (_isRegisteringDevice) {
      debugPrint(
        'عملية تسجيل الجهاز جارية بالفعل',
      );
      return;
    }

    _isRegisteringDevice = true;

    try {
      final requestBody = {
        'customer_id': cleanCustomerId,
        'token': cleanToken,
      };

      debugPrint(
        '========== REGISTER DEVICE START =========='
      );

      final FunctionResponse response =
          await supabase.functions.invoke(
        'register-device',
        body: requestBody,
      );

      debugPrint(
        'Register-device status: ${response.status}',
      );

      debugPrint(
        'Register-device response: ${response.data}',
      );

      final data = response.data;

      final bool success =
          response.status >= 200 &&
          response.status < 300 &&
          data is Map &&
          data['success'] == true;

      if (!success) {
        debugPrint(
          'فشل ربط العميل بالجهاز',
        );
        return;
      }

      _lastRegisteredPair = currentPair;

      debugPrint(
        'تم ربط العميل بالتوكن بنجاح',
      );
    } catch (e, stackTrace) {
      debugPrint(
        'Register device error: $e',
      );

      debugPrintStack(
        stackTrace: stackTrace,
      );
    } finally {
      _isRegisteringDevice = false;

      debugPrint(
        '========== REGISTER DEVICE END =========='
      );
    }
  }

  void clearLastRegisteredPair() {
    _lastRegisteredPair = null;
  }
}