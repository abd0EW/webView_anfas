import 'package:webview_flutter/webview_flutter.dart';

class WebvieServices {
  Future<void> goBack(WebViewController controller) async {
    if (await controller.canGoBack() == true) {
      await controller.goBack();
    }
  }

  Future<void> loadRequest(WebViewController controller, String url) async {
    await controller.loadRequest(Uri.parse(url));
  }
}
