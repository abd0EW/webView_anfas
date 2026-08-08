import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class NoInternetPage extends StatelessWidget {
  final Future<void> Function() onRetry;

  const NoInternetPage({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xff071B33),
      body: RefreshIndicator(
        backgroundColor: const Color.fromARGB(255, 36, 69, 97),
        color: const Color(0xFFD4AF37),
        onRefresh: onRetry,
        child: SingleChildScrollView(
          // AlwaysScrollableScrollPhysics ضرورية جداً لتمكين السحب حتى لو الشاشة مش محتاجة سكرول
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: MediaQuery.of(context).size.height,
            child: Stack(
              children: [
                /// الخلفية
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xff071B33),
                          Color(0xff0B2447),
                          Color(0xff061524),
                        ],
                      ),
                    ),
                  ),
                ),

                /// دوائر ديكورية
                Positioned(
                  top: -80,
                  right: -60,
                  child: _BlurCircle(
                    size: 220,
                    color: const Color(0xFFD4AF37).withValues(alpha: .12),
                  ),
                ),

                Positioned(
                  bottom: -100,
                  left: -80,
                  child: _BlurCircle(
                    size: 260,
                    color: Colors.white.withValues(alpha: .05),
                  ),
                ),

                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: .8, end: 1),
                          duration: const Duration(milliseconds: 700),
                          curve: Curves.easeOutBack,
                          builder: (context, value, child) {
                            return Transform.scale(scale: value, child: child);
                          },
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(30),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                              child: Container(
                                width: 150,
                                height: 150,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: .08),
                                  borderRadius: BorderRadius.circular(30),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: .15),
                                  ),
                                ),
                                child: const Icon(
                                  CupertinoIcons.wifi_exclamationmark,
                                  color: Color(0xFFD4AF37),
                                  size: 70,
                                ),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 40),

                        const Text(
                          "انقطع الاتصال",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                            letterSpacing: .5,
                          ),
                        ),

                        const SizedBox(height: 16),

                        Text(
                          "تعذر الوصول إلى المتجر حالياً.\nيرجى التأكد من اتصالك بالإنترنت ثم إعادة المحاولة.",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: .75),
                            fontSize: 16,
                            height: 1.7,
                          ),
                        ),

                        const SizedBox(height: 40),

                        SizedBox(
                          width: double.infinity,
                          height: 58,
                          child: ElevatedButton(
                            onPressed: onRetry,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFD4AF37),
                              foregroundColor: const Color(0xff071B33),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.refresh_rounded),
                                SizedBox(width: 10),
                                Text(
                                  "إعادة المحاولة",
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 22),

                        Text(
                          "اسحب للأسفل لإعادة التحديث",
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: .45),
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BlurCircle extends StatelessWidget {
  final double size;
  final Color color;

  const _BlurCircle({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 70, sigmaY: 70),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}
