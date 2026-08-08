import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/Features/web_view/data/repo/repoLogin.dart';
import 'package:flutter_application_1/Features/web_view/data/services/webvie_services.dart';
import 'package:flutter_application_1/Features/web_view/presentition/model_view/no_internet_page.dart';
import 'package:flutter_application_1/Features/web_view/presentition/model_view/web_view_error_page.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_refresher/webview_refresher.dart';
import 'package:url_launcher/url_launcher.dart';

class WebviewModel extends StatefulWidget {
  const WebviewModel({super.key, required this.webvieServices});

  final WebvieServices webvieServices;

  @override
  State<WebviewModel> createState() => _WebviewModelState();
}

class _WebviewModelState extends State<WebviewModel>
    with SingleTickerProviderStateMixin {
  late WebViewController controller;
  late StreamSubscription<InternetStatus> internetStatusSubscription;
  late Repologin repo;

  bool hasInternet = true;
  bool hasError = false;
  bool isClearingPage = false;
  int pageLoadProgress = 0;

  String currentUrl = 'https://anfas-aloud.com/';
  WebViewController get webViewController => controller;

  // ============================================================
  // Initialize WebView
  // ============================================================

  void initialize() {
    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'Flutter',
        onMessageReceived: (message) {
          debugPrint('JavaScript Message: ${message.message}');
        },
      )
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          // ============================================================
          // Navigation Request
          // ============================================================
          onNavigationRequest: (NavigationRequest request) async {
            final url = request.url;
            final uri = Uri.tryParse(url);

            debugPrint('NAVIGATION REQUEST: $url');

            if (uri == null) {
              return NavigationDecision.prevent;
            }

            final host = uri.host.toLowerCase();
            final path = uri.path.toLowerCase();
            final scheme = uri.scheme.toLowerCase();

            // ==========================================================
            // 🚫 Google / Facebook / Apple Login فقط
            // ==========================================================
            if (scheme != 'http' && scheme != 'https') {
              await launchUrl(uri, mode: LaunchMode.externalApplication);

              return NavigationDecision.prevent;
            }
            final isBlockedLogin =
                host == 'accounts.salla.com' &&
                (path == '/social-login/google' ||
                    path == '/social-login/facebook' ||
                    path == '/social-login/apple');

            if (isBlockedLogin) {
              debugPrint('🚫 BLOCKED SOCIAL LOGIN: $url');

              if (mounted) {
                ScaffoldMessenger.of(context).clearSnackBars();

                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'عذرًا، يرجى التسجيل باستخدام البريد الإلكتروني فقط',
                      textAlign: TextAlign.center,
                    ),
                    duration: Duration(seconds: 3),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
                await controller.reload();
              }

              return NavigationDecision.prevent;
            }

            // ==========================================================
            // 🌍 أي intent خارجي
            // ==========================================================

            if (scheme == 'intent') {
              debugPrint('🌍 EXTERNAL INTENT: $url');

              try {
                final cleanUrl = url
                    .replaceFirst(
                      RegExp(r'#Intent.*$', caseSensitive: false),
                      '',
                    )
                    .replaceFirst('intent://', 'https://');

                final externalUri = Uri.tryParse(cleanUrl);

                if (externalUri != null) {
                  await launchUrl(
                    externalUri,
                    mode: LaunchMode.externalApplication,
                  );
                }
              } catch (e) {
                debugPrint('External intent error: $e');
              }

              return NavigationDecision.prevent;
            }

            // ==========================================================
            // 🌍 أي رابط خارجي HTTP / HTTPS
            // ==========================================================

            if (scheme == 'http' || scheme == 'https') {
              final isMyWebsite =
                  host == 'anfas-aloud.com' ||
                  host.endsWith('.anfas-aloud.com');

              if (!isMyWebsite) {
                debugPrint('🌍 EXTERNAL URL: $url');

                try {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                } catch (e) {
                  debugPrint('External URL error: $e');
                }

                return NavigationDecision.prevent;
              }
            }

            // ==========================================================
            // 🏠 روابط موقعك
            // ==========================================================

            return NavigationDecision.navigate;
          },

          // ============================================================
          // Web Resource Error
          // ============================================================
          onWebResourceError: (error) {
            if (!mounted) return;

            final failedUrl = error.url ?? '';
            final lowerUrl = failedUrl.toLowerCase();

            debugPrint('''
==============================
WEB RESOURCE ERROR
URL: $failedUrl
Description: ${error.description}
Code: ${error.errorCode}
MainFrame: ${error.isForMainFrame}
Type: ${error.errorType}
==============================
''');

            // ==========================================================
            // intent:// مش Error حقيقي
            // ==========================================================

            if (lowerUrl.startsWith('intent://')) {
              return;
            }

            // ==========================================================
            // أخطاء الـ Resources الداخلية
            // ==========================================================

            if (error.isForMainFrame != true) {
              return;
            }

            // ==========================================================
            // Google / Facebook / Apple Login
            // ==========================================================

            final uri = Uri.tryParse(failedUrl);

            if (uri != null) {
              final host = uri.host.toLowerCase();
              final path = uri.path.toLowerCase();

              final isBlockedLogin =
                  host == 'accounts.salla.com' &&
                  (path == '/social-login/google' ||
                      path == '/social-login/facebook' ||
                      path == '/social-login/apple');

              if (isBlockedLogin) {
                debugPrint(
                  '🚫 Ignoring blocked social login error: $failedUrl',
                );

                return;
              }
            }

            // ==========================================================
            // Error حقيقي في الصفحة الرئيسية
            // ==========================================================

            debugPrint('❌ REAL WEBVIEW ERROR');

            isClearingPage = true;

            setState(() {
              hasError = true;
              pageLoadProgress = 0;
            });

            controller.loadHtmlString('<html><body></body></html>');
          },
          // ============================================================
          // Page Started
          // ============================================================
          onPageStarted: (url) {
            if (!mounted) return;

            debugPrint('PAGE STARTED: $url');

            if (url.startsWith('data:text/html') || url == 'about:blank') {
              return;
            }

            setState(() {
              pageLoadProgress = 0;
            });
          },

          // ============================================================
          // Loading Progress
          // ============================================================
          onProgress: (progress) {
            if (!mounted) return;

            setState(() {
              pageLoadProgress = progress;
            });
          },

          // ============================================================
          // Page Finished
          // ============================================================
          onPageFinished: (url) async {
            if (!mounted) return;

            debugPrint('PAGE FINISHED: $url');

            // الصفحة اللي إحنا مسحناها بسبب Error
            if (isClearingPage || url.startsWith('data:text/html')) {
              pageLoadProgress = 100;
              return;
            }

            setState(() {
              pageLoadProgress = 100;
              hasError = false;
            });

            // فحص Session الخاصة بـ Salla
            await repo.inspectSallaSession();
          },

          // ============================================================
          // HTTP Error
          // ============================================================
          onHttpError: (error) {
            final statusCode = error.response?.statusCode ?? 0;

            final url = error.response?.uri?.toString() ?? '';

            debugPrint('''
==============================
HTTP ERROR
Status: $statusCode
URL: $url
==============================
''');

            if (!mounted) return;

            // ==========================================================
            // 3xx
            //
            // Redirect طبيعي، تجاهله.
            // ==========================================================
            if (statusCode >= 300 && statusCode < 400) {
              return;
            }

            // ==========================================================
            // 4xx
            //
            // ما نحولهاش مباشرة لصفحة Error عامة.
            // ممكن تكون جزء من login / API / resource.
            // ==========================================================
            if (statusCode >= 400 && statusCode < 500) {
              return;
            }

            // ==========================================================
            // 5xx
            //
            // Server Error حقيقي
            // ==========================================================
            if (statusCode >= 500) {
              isClearingPage = true;

              setState(() {
                hasError = true;
                pageLoadProgress = 0;
              });

              controller.loadHtmlString('<html><body></body></html>');
            }
          },

          // ============================================================
          // SSL Error
          // ============================================================
          onSslAuthError: (request) {
            debugPrint('SSL AUTH ERROR: $request');

            if (!mounted) return;

            isClearingPage = true;

            setState(() {
              hasError = true;
              pageLoadProgress = 0;
            });

            controller.loadHtmlString('<html><body></body></html>');
          },

          // ============================================================
          // URL Changed
          // ============================================================
          onUrlChange: (change) {
            if (!mounted) return;

            final url = change.url;

            debugPrint('URL CHANGED: $url');

            if (url != null &&
                url.isNotEmpty &&
                !url.startsWith('data:text/html') &&
                url != 'about:blank') {
              setState(() {
                currentUrl = url;
              });
            }
          },
        ),
      );

    // ================================================================
    // Repository
    // ================================================================

    repo = Repologin(
      controller,
      localNotificationsPlugin: FlutterLocalNotificationsPlugin(),
    );

    repo.initialize();

    // ================================================================
    // Initial URL
    // ================================================================

    widget.webvieServices.loadRequest(controller, currentUrl);
  }
  // ============================================================
  // Refresh WebView
  // ============================================================

  Future<void> onRefreshPage() async {
    if (!mounted) return;

    isClearingPage =
        false; // 👈 3. إعادة إرسال العلم عند محاولة التحميل من جديد

    setState(() {
      pageLoadProgress = 0;
      hasError = false;
    });

    if (!hasInternet) return;

    await widget.webvieServices.loadRequest(controller, currentUrl);
  }

  // ============================================================
  // Internet Connection Listener
  // ============================================================

  StreamSubscription<InternetStatus> checkInternetConnection() {
    return InternetConnection().onStatusChange.listen((status) async {
      if (!mounted) return;

      final connected = status == InternetStatus.connected;

      setState(() {
        hasInternet = connected;
      });

      if (connected) {
        await onRefreshPage();
      }
    });
  }

  // ============================================================
  // InitState
  // ============================================================

  @override
  void initState() {
    super.initState();
    internetStatusSubscription = checkInternetConnection();

    initialize();
  }

  // ============================================================
  // Dispose
  // ============================================================

  @override
  void dispose() {
    internetStatusSubscription.cancel();

    super.dispose();
  }

  // ============================================================
  // Build
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (await controller.canGoBack()) {
          await widget.webvieServices.goBack(controller);
        }
      },
      child: Scaffold(
        body: Stack(
          children: [
            // ==================================================
            // WebView
            // ==================================================
            Positioned.fill(
              child: WebviewRefresher(
                controller: controller,
                onRefresh: onRefreshPage,
              ),
            ),

            // ==================================================
            // Loading Progress
            // ==================================================
            if (pageLoadProgress < 100 && hasInternet && !hasError)
              Positioned(
                top: 10,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(
                  value: pageLoadProgress / 100,
                  minHeight: 3,
                  color: const Color(0xFFD4AF37),
                  backgroundColor: const Color(0xFF0B1F3A),
                ),
              ),

            // ==================================================
            // No Internet Page View
            // ==================================================
            if (!hasInternet)
              Positioned.fill(
                child: NoInternetPage(
                  onRetry: () async {
                    await onRefreshPage();
                  },
                ),
              )
            // ==================================================
            // WebView Error Page View
            // ==================================================
            else if (hasError)
              Positioned.fill(
                child: WebViewErrorPage(
                  onRetry: () async {
                    await onRefreshPage();
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
