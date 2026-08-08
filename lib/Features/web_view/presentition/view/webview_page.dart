import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_application_1/Features/web_view/data/services/webvie_services.dart';
import 'package:flutter_application_1/Features/web_view/presentition/model_view/webview_model.dart';

class WebviewPage extends StatelessWidget {
  const WebviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(body: WebviewModel(webvieServices: WebvieServices()));
  }
}
