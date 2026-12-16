import 'package:material_ui/material_ui.dart';

import '../../utils/app_styles.dart';

class TermsPrivacyScreen extends StatelessWidget {
  const TermsPrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/auth/auth_background.png',
              fit: BoxFit.cover,
              alignment: Alignment.center,
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _buildTopBar(context),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(24, 10, 24, 30),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: AppStyles.authMaxWidth,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Terms & Privacy Policy',
                              style: AppStyles.pageTitleNavy,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Last updated: October 2026',
                              style: AppStyles.pageSubtitle.copyWith(
                                color: AppStyles.grey,
                              ),
                            ),
                            const SizedBox(height: 22),

                            _buildIntroCard(),

                            const SizedBox(height: 24),

                            _buildSection(
                              title: 'About MomEase',
                              content:
                                  'MomEase is designed to support mothers and families throughout pregnancy and maternal care. The app provides tools for health tracking, appointments, communication, educational resources, and other pregnancy-related services.',
                            ),

                            _buildSection(
                              title: 'Use of MomEase',
                              content:
                                  'You agree to provide accurate information when creating and using your account. You are responsible for keeping your account information up to date and using MomEase appropriately.',
                            ),

                            _buildSection(
                              title: 'Health Information',
                              content:
                                  'Information provided through MomEase is intended for general support and informational purposes. It does not replace professional medical advice, diagnosis, or treatment. Always consult a qualified healthcare professional when you have concerns about your health or pregnancy.',
                            ),

                            _buildSection(
                              title: 'Privacy & Data',
                              content:
                                  'MomEase may store information you provide, such as your account details, pregnancy-related information, health records, appointments, and activity within the app. This information is used to provide and improve MomEase services and should only be accessed by authorised users where appropriate.',
                            ),

                            _buildSection(
                              title: 'Account Security',
                              content:
                                  'You are responsible for protecting your account credentials. Do not share your password with others. Please contact MomEase support if you believe your account has been accessed without permission.',
                            ),

                            _buildSection(
                              title: 'Emergency Use',
                              content:
                                  'MomEase is not a replacement for emergency medical services. If you believe you or another person is experiencing a medical emergency, contact the appropriate emergency services or seek immediate medical assistance.',
                            ),

                            _buildSection(
                              title: 'Changes to These Terms',
                              content:
                                  'These terms and privacy practices may be updated when MomEase services or requirements change. Updated information will be made available through the application when appropriate.',
                            ),

                            _buildSection(
                              title: 'Contact',
                              content:
                                  'If you have questions about these terms, privacy, or the use of MomEase, please contact the MomEase support team.',
                              showDivider: false,
                            ),

                            const SizedBox(height: 14),

                            _buildCloseButton(context),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 20, 6),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            tooltip: 'Back',
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppStyles.navy,
              size: 20,
            ),
          ),
          const Expanded(
            child: Text(
              'Terms & Privacy',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppStyles.navy,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _buildIntroCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppStyles.softPurpleBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppStyles.softPurple,
          width: 1,
        ),
      ),
      child: Text(
        'Please read these terms before using MomEase. '
        'By creating an account, you agree to use the platform responsibly '
        'and acknowledge how your information may be used to provide MomEase services.',
        style: AppStyles.bottomText.copyWith(
          color: AppStyles.navy,
          height: 1.55,
        ),
      ),
    );
  }

  Widget _buildSection({
    required String title,
    required String content,
    bool showDivider = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppStyles.navy,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          content,
          style: AppStyles.bottomText.copyWith(
            color: AppStyles.grey,
            height: 1.6,
          ),
        ),
        if (showDivider) ...[
          const SizedBox(height: 18),
          const Divider(
            color: AppStyles.divider,
            thickness: 1,
            height: 1,
          ),
          const SizedBox(height: 18),
        ],
      ],
    );
  }

  Widget _buildCloseButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: AppStyles.primaryButtonHeight,
      child: DecoratedBox(
        decoration: AppStyles.primaryButtonDecoration(),
        child: ElevatedButton(
          onPressed: () => Navigator.of(context).pop(),
          style: AppStyles.primaryButtonStyle(),
          child: const Text(
            'Back',
            style: AppStyles.primaryButtonText,
          ),
        ),
      ),
    );
  }
}