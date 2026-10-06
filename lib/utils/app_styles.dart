import 'package:flutter/material.dart';

/// ============================================================================
/// MomEase Global UI Styles
/// ============================================================================
///
/// Centralised design system for MomEase.
///
/// Rules:
/// - Same UI hierarchy = same typography.
/// - Responsive layouts should change spacing/layout before changing font size.
/// - Primary buttons use the same height, radius and text style.
/// - Authentication / registration pages should reuse these styles.
///
class AppStyles {
  AppStyles._();

  // ==========================================================================
  // BRAND COLOURS
  // ==========================================================================

  static const Color navy = Color(0xFF172052);
  static const Color pink = Color(0xFFFF5C9F);
  static const Color purple = Color(0xFF8E6BE8);

  // ==========================================================================
  // TEXT COLOURS
  // ==========================================================================

  static const Color grey = Color(0xFF85829B);
  static const Color textGrey = Color(0xFF77759A);
  static const Color hintGrey = Color(0xFFA7A4B7);

  // ==========================================================================
  // FORM / BORDER COLOURS
  // ==========================================================================

  static const Color fieldBorder = Color(0xFFF2B8D1);
  static const Color divider = Color(0xFFDCD5F5);
  static const Color softPurple = Color(0xFFE8DFFC);

  static const Color error = Color(0xFFFF789C);

  // ==========================================================================
  // PASSWORD STRENGTH COLOURS
  // ==========================================================================
  //
  // Shared by all MomEase registration pages:
  //
  // Pregnant Woman
  // Caregiver
  // Recovery Centre Provider
  //
  // Candy / pastel colours are used so that password security feedback
  // remains visually clear while matching the MomEase design language.
  // ==========================================================================

  /// Weak password - candy pastel red.
  static const Color passwordWeak = Color(0xFFFF8FA3);

  /// Medium password - candy pastel yellow.
  static const Color passwordMedium = Color(0xFFF6C85F);

  /// Strong password - candy pastel green.
  static const Color passwordStrong = Color(0xFF72D6A0);

  // ==========================================================================
  // BACKGROUND COLOURS
  // ==========================================================================

  static const Color white = Colors.white;

  static const Color softPinkBackground = Color(0xFFFFF1F7);
  static const Color softPurpleBackground = Color(0xFFF6F1FF);
  static const Color softBlueBackground = Color(0xFFF0F8FF);

  // ==========================================================================
  // GRADIENTS
  // ==========================================================================

  static const LinearGradient primaryGradient = LinearGradient(
    colors: [
      Color(0xFFFF6CAF),
      Color(0xFFFF5599),
    ],
  );

  // ==========================================================================
  // PAGE TITLE
  // ==========================================================================
  //
  // Examples:
  // Welcome Back
  // Forgot Password?
  // Choose Your Role
  // Create New Account
  // Create Caregiver Account
  // Create Recovery Centre Account
  //
  // Use copyWith(color: ...) when part of the title is pink.
  // ==========================================================================

  static const TextStyle pageTitle = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w800,
    height: 1.05,
  );

  static const TextStyle pageTitleNavy = TextStyle(
    color: navy,
    fontSize: 24,
    fontWeight: FontWeight.w800,
    height: 1.05,
  );

  static const TextStyle pageTitlePink = TextStyle(
    color: pink,
    fontSize: 24,
    fontWeight: FontWeight.w800,
    height: 1.05,
  );

  // ==========================================================================
  // PAGE SUBTITLE
  // ==========================================================================
  //
  // Examples:
  // Continue your journey with MomEase ♥
  // Start your journey with MomEase ♥
  // Join MomEase to support your loved one ♥
  // Register your centre with MomEase ♥
  // ==========================================================================

  static const TextStyle pageSubtitle = TextStyle(
    color: grey,
    fontSize: 10.5,
    fontWeight: FontWeight.w400,
    height: 1.4,
  );

  // ==========================================================================
  // SECTION TITLE
  // ==========================================================================
  //
  // Mainly for multi-step / content sections.
  //
  // Examples:
  // Centre Information
  // Contact & Account
  // Review & Create
  // ==========================================================================

  static const TextStyle sectionTitle = TextStyle(
    color: navy,
    fontSize: 17,
    fontWeight: FontWeight.w800,
    height: 1.2,
  );

  static const TextStyle sectionSubtitle = TextStyle(
    color: grey,
    fontSize: 10.5,
    fontWeight: FontWeight.w400,
    height: 1.4,
  );

  // ==========================================================================
  // INPUT LABEL
  // ==========================================================================
  //
  // Examples:
  // Email Address
  // Password
  // Full Name
  // Phone Number
  // Centre Name
  // ==========================================================================

  static const TextStyle inputLabel = TextStyle(
    color: navy,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );

  // ==========================================================================
  // INPUT TEXT
  // ==========================================================================

  static const TextStyle inputText = TextStyle(
    color: navy,
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
    height: 1.2,
  );

  // ==========================================================================
  // INPUT HINT
  // ==========================================================================

  static const TextStyle inputHint = TextStyle(
    color: hintGrey,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.2,
  );

  // ==========================================================================
  // VALIDATION ERROR
  // ==========================================================================

  static const TextStyle errorText = TextStyle(
    color: error,
    fontSize: 9.5,
    fontWeight: FontWeight.w400,
    height: 1.0,
  );

  // ==========================================================================
  // PRIMARY BUTTON
  // ==========================================================================
  //
  // Examples:
  // Log In
  // Continue
  // Create Account
  // Send Reset Link
  // Reset Password
  // Next
  // Review
  // ==========================================================================

  static const TextStyle primaryButtonText = TextStyle(
    color: Colors.white,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.2,
  );

  // ==========================================================================
  // SECONDARY BUTTON
  // ==========================================================================
  //
  // Example:
  // Continue with Google
  // ==========================================================================

  static const TextStyle secondaryButtonText = TextStyle(
    color: navy,
    fontSize: 12.5,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );

  // ==========================================================================
  // TEXT BUTTON
  // ==========================================================================
  //
  // Examples:
  // Back
  // Previous
  // Forgot Password?
  // Edit
  // ==========================================================================

  static const TextStyle textButton = TextStyle(
    color: purple,
    fontSize: 11,
    fontWeight: FontWeight.w600,
    height: 1.2,
  );

  // ==========================================================================
  // BOTTOM QUESTION / ACTION
  // ==========================================================================
  //
  // Examples:
  // Don't have an account?
  // Already have an account?
  //
  // Create Account
  // Log In
  // ==========================================================================

  static const TextStyle bottomText = TextStyle(
    color: navy,
    fontSize: 11,
    fontWeight: FontWeight.w500,
    height: 1.2,
  );

  static const TextStyle bottomAction = TextStyle(
    color: pink,
    fontSize: 11,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );

  // ==========================================================================
  // HELPER TEXT
  // ==========================================================================
  //
  // Example:
  // Use the code provided by the pregnant woman
  // ==========================================================================

  static const TextStyle helperText = TextStyle(
    color: grey,
    fontSize: 10,
    fontWeight: FontWeight.w400,
    height: 1.35,
  );

  // ==========================================================================
  // SMALL TEXT
  // ==========================================================================

  static const TextStyle smallText = TextStyle(
    color: grey,
    fontSize: 10,
    fontWeight: FontWeight.w400,
    height: 1.3,
  );

  // ==========================================================================
  // TERMS & PRIVACY
  // ==========================================================================

  static const TextStyle termsText = TextStyle(
    color: grey,
    fontSize: 10,
    fontWeight: FontWeight.w400,
    height: 1.3,
  );

  static const TextStyle termsAction = TextStyle(
    color: purple,
    fontSize: 10,
    fontWeight: FontWeight.w600,
    height: 1.3,
  );

  // ==========================================================================
  // STEP INDICATOR
  // ==========================================================================
  //
  // Provider registration:
  // Centre → Account → Review
  // ==========================================================================

  static const TextStyle stepLabel = TextStyle(
    color: navy,
    fontSize: 10,
    fontWeight: FontWeight.w500,
    height: 1.2,
  );

  static const TextStyle stepLabelActive = TextStyle(
    color: pink,
    fontSize: 10,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );

  static const TextStyle stepNumber = TextStyle(
    color: navy,
    fontSize: 11,
    fontWeight: FontWeight.w700,
    height: 1.0,
  );

  static const TextStyle stepNumberActive = TextStyle(
    color: Colors.white,
    fontSize: 11,
    fontWeight: FontWeight.w700,
    height: 1.0,
  );

  // ==========================================================================
  // REVIEW CARD
  // ==========================================================================

  static const TextStyle reviewCardTitle = TextStyle(
    color: navy,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );

  static const TextStyle reviewLabel = TextStyle(
    color: grey,
    fontSize: 10,
    fontWeight: FontWeight.w500,
    height: 1.3,
  );

  static const TextStyle reviewValue = TextStyle(
    color: navy,
    fontSize: 10.5,
    fontWeight: FontWeight.w600,
    height: 1.35,
  );

  // ==========================================================================
  // COMMON COMPONENT SIZES
  // ==========================================================================

  /// All main pink action buttons.
  static const double primaryButtonHeight = 48.0;

  /// Google / secondary outlined buttons.
  static const double secondaryButtonHeight = 46.0;

  /// Standard form field visual height target.
  static const double inputHeight = 52.0;

  /// Main pink button radius.
  static const double primaryButtonRadius = 25.0;

  /// Secondary / Google button radius.
  static const double secondaryButtonRadius = 24.0;

  /// Standard input radius.
  static const double inputRadius = 12.0;

  /// Standard card radius.
  static const double cardRadius = 16.0;

  /// Auth / registration content maximum width on larger screens.
  static const double authMaxWidth = 480.0;

  // ==========================================================================
  // ICON SIZES
  // ==========================================================================

  static const double inputIconSize = 20.0;

  static const double buttonIconSize = 21.0;

  static const double googleIconSize = 23.0;

  // ==========================================================================
  // COMMON BORDER SIDES
  // ==========================================================================

  static const BorderSide normalFieldBorder = BorderSide(
    color: fieldBorder,
    width: 1.0,
  );

  static const BorderSide focusedFieldBorder = BorderSide(
    color: pink,
    width: 1.4,
  );

  static const BorderSide errorFieldBorder = BorderSide(
    color: error,
    width: 1.1,
  );

  // ==========================================================================
  // COMMON INPUT DECORATION
  // ==========================================================================
  //
  // Usage:
  //
  // decoration: AppStyles.inputDecoration(
  //   hintText: 'Enter your email address',
  //   prefixIcon: Icons.mail_outline_rounded,
  // );
  //
  // ==========================================================================

  static InputDecoration inputDecoration({
    required String hintText,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: inputHint,
      prefixIcon: Icon(
        prefixIcon,
        color: purple,
        size: inputIconSize,
      ),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Colors.white.withValues(
        alpha: 0.72,
      ),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 16,
      ),
      errorStyle: errorText,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(
          inputRadius,
        ),
        borderSide: normalFieldBorder,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(
          inputRadius,
        ),
        borderSide: focusedFieldBorder,
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(
          inputRadius,
        ),
        borderSide: errorFieldBorder,
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(
          inputRadius,
        ),
        borderSide: focusedFieldBorder,
      ),
    );
  }

  // ==========================================================================
  // PRIMARY BUTTON DECORATION
  // ==========================================================================

  static BoxDecoration primaryButtonDecoration() {
    return BoxDecoration(
      gradient: primaryGradient,
      borderRadius: BorderRadius.circular(
        primaryButtonRadius,
      ),
      boxShadow: [
        BoxShadow(
          color: pink.withValues(
            alpha: 0.20,
          ),
          blurRadius: 11,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }

  // ==========================================================================
  // PRIMARY BUTTON STYLE
  // ==========================================================================

  static ButtonStyle primaryButtonStyle() {
    return ElevatedButton.styleFrom(
      backgroundColor: Colors.transparent,
      disabledBackgroundColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(
          primaryButtonRadius,
        ),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
      ),
    );
  }

  // ==========================================================================
  // SECONDARY / GOOGLE BUTTON STYLE
  // ==========================================================================

  static ButtonStyle secondaryButtonStyle() {
    return OutlinedButton.styleFrom(
      backgroundColor: Colors.white.withValues(
        alpha: 0.76,
      ),
      foregroundColor: navy,
      side: const BorderSide(
        color: Color(0xFFE0DDEA),
        width: 1,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(
          secondaryButtonRadius,
        ),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: 18,
      ),
    );
  }

  // ==========================================================================
  // STANDARD TEXT BUTTON STYLE
  // ==========================================================================

  static ButtonStyle textButtonStyle() {
    return TextButton.styleFrom(
      foregroundColor: purple,
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 5,
      ),
      minimumSize: const Size(
        0,
        32,
      ),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}