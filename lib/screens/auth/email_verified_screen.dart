import 'package:material_ui/material_ui.dart';

import '../../utils/app_styles.dart';

class EmailVerifiedScreen extends StatelessWidget {
  const EmailVerifiedScreen({super.key, required this.onContinueToLogin});

  final VoidCallback onContinueToLogin;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final double screenWidth = constraints.maxWidth;
          final double screenHeight = constraints.maxHeight;

          final double horizontalPadding = (screenWidth * 0.075).clamp(
            22.0,
            34.0,
          );

          final double contentMaxWidth = screenWidth >= 600
              ? AppStyles.authMaxWidth
              : screenWidth;

          final double bunnySize = (screenWidth * 0.38).clamp(130.0, 175.0);

          final bool compactHeight = screenHeight < 700;

          return Stack(
            fit: StackFit.expand,
            children: [
              // =========================================================
              // BACKGROUND
              // =========================================================
              Positioned.fill(
                child: Image.asset(
                  'assets/images/auth/auth_background.png',
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                ),
              ),

              // =========================================================
              // CONTENT
              // =========================================================
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPadding,
                      vertical: 24,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: contentMaxWidth),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // =================================================
                          // MOM EASE LOGO
                          // =================================================
                          Image.asset(
                            'assets/images/branding/momease_logo.png',
                            width: (screenWidth * 0.48).clamp(175.0, 220.0),
                            fit: BoxFit.contain,
                          ),

                          SizedBox(height: compactHeight ? 24 : 36),

                          // =================================================
                          // SUCCESS CARD
                          // =================================================
                          Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.topCenter,
                            children: [
                              Container(
                                width: double.infinity,
                                margin: EdgeInsets.only(top: bunnySize * 0.45),
                                padding: EdgeInsets.fromLTRB(
                                  26,
                                  bunnySize * 0.60,
                                  26,
                                  26,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(28),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.08,
                                      ),
                                      blurRadius: 28,
                                      offset: const Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // =========================================
                                    // TITLE
                                    // =========================================
                                    ShaderMask(
                                      shaderCallback: (bounds) {
                                        return const LinearGradient(
                                          colors: [
                                            Color(0xFFFF5C9F),
                                            Color(0xFF8E6BE8),
                                          ],
                                        ).createShader(bounds);
                                      },
                                      child: const Text(
                                        'Email Verified!',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 28,
                                          fontWeight: FontWeight.w800,
                                          height: 1.15,
                                        ),
                                      ),
                                    ),

                                    const SizedBox(height: 14),

                                    // =========================================
                                    // MAIN MESSAGE
                                    // =========================================
                                    Text(
                                      'Your email has been verified successfully.',
                                      textAlign: TextAlign.center,
                                      style: AppStyles.bottomText.copyWith(
                                        color: AppStyles.navy,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        height: 1.5,
                                      ),
                                    ),

                                    const SizedBox(height: 8),

                                    // =========================================
                                    // SECONDARY MESSAGE
                                    // =========================================
                                    Text(
                                      'You can now log in to MomEase and continue your journey.',
                                      textAlign: TextAlign.center,
                                      style: AppStyles.bottomText.copyWith(
                                        color: AppStyles.grey,
                                        height: 1.5,
                                      ),
                                    ),

                                    const SizedBox(height: 24),

                                    // =========================================
                                    // CONTINUE BUTTON
                                    // =========================================
                                    SizedBox(
                                      width: double.infinity,
                                      height: AppStyles.primaryButtonHeight,
                                      child: DecoratedBox(
                                        decoration:
                                            AppStyles.primaryButtonDecoration(),
                                        child: ElevatedButton(
                                          onPressed: onContinueToLogin,
                                          style: AppStyles.primaryButtonStyle(),
                                          child: const Text(
                                            'Continue to Log In',
                                            style: AppStyles.primaryButtonText,
                                          ),
                                        ),
                                      ),
                                    ),

                                    const SizedBox(height: 16),

                                    // =========================================
                                    // FOOTER
                                    // =========================================
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Welcome to MomEase',
                                          style: AppStyles.bottomText.copyWith(
                                            color: AppStyles.grey,
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        const Text(
                                          '♥',
                                          style: TextStyle(
                                            color: AppStyles.pink,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),

                              // =================================================
                              // SUCCESS BUNNY
                              // =================================================
                              Positioned(
                                top: 0,
                                child: IgnorePointer(
                                  child: Image.asset(
                                    'assets/images/bunny/bunny_success_message.png',
                                    width: bunnySize,
                                    height: bunnySize,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          SizedBox(height: compactHeight ? 18 : 26),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
