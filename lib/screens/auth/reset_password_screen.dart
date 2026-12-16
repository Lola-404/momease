import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../utils/app_styles.dart';
import '../../widgets/error_dialog.dart';
import '../../widgets/success_dialog.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  // ==========================================================================
  // ASSETS
  // ==========================================================================

  static const String _logoAsset =
      'assets/images/branding/momease_logo.png';

  static const String _bunnyAsset =
      'assets/images/bunny/bunny_reset_password.png';

  static const String _backgroundAsset =
      'assets/images/auth/auth_background.png';

  // ==========================================================================
  // CONTROLLERS
  // ==========================================================================

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _passwordController =
      TextEditingController();

  final TextEditingController _confirmPasswordController =
      TextEditingController();

  final SupabaseClient _supabase = Supabase.instance.client;

  // ==========================================================================
  // STATE
  // ==========================================================================

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;

  // ==========================================================================
  // PASSWORD VALIDATION
  // ==========================================================================

  bool get _hasMinimumLength =>
      _passwordController.text.length >= 8;

  bool get _hasLetter =>
      RegExp(r'[A-Za-z]').hasMatch(_passwordController.text);

  bool get _hasUppercase =>
      RegExp(r'[A-Z]').hasMatch(_passwordController.text);

  bool get _hasLowercase =>
      RegExp(r'[a-z]').hasMatch(_passwordController.text);

  bool get _hasNumber =>
      RegExp(r'[0-9]').hasMatch(_passwordController.text);

  bool get _hasSpecialCharacter =>
      RegExp(r'[^A-Za-z0-9]').hasMatch(_passwordController.text);

  bool get _passwordsMatch =>
      _passwordController.text.isNotEmpty &&
      _passwordController.text ==
          _confirmPasswordController.text;

  bool get _isPasswordValid =>
      _hasMinimumLength && _hasLetter && _hasNumber;

  // ==========================================================================
  // PASSWORD STRENGTH
  // ==========================================================================

  int get _passwordStrengthScore {
    final String password = _passwordController.text;

    if (password.isEmpty) {
      return 0;
    }

    int score = 0;

    if (password.length >= 8) score++;
    if (password.length >= 12) score++;
    if (_hasLowercase) score++;
    if (_hasUppercase) score++;
    if (_hasNumber) score++;
    if (_hasSpecialCharacter) score++;

    return score;
  }

  String get _passwordStrengthLabel {
    if (_passwordController.text.isEmpty) {
      return '';
    }

    final int score = _passwordStrengthScore;

    if (score <= 2) {
      return 'Weak';
    }

    if (score <= 4) {
      return 'Medium';
    }

    return 'Strong';
  }

  Color get _passwordStrengthColor {
    switch (_passwordStrengthLabel) {
      case 'Strong':
        return AppStyles.passwordStrong;

      case 'Medium':
        return AppStyles.passwordMedium;

      case 'Weak':
        return AppStyles.passwordWeak;

      default:
        return AppStyles.grey;
    }
  }

  double get _passwordStrengthProgress {
    switch (_passwordStrengthLabel) {
      case 'Strong':
        return 1.0;

      case 'Medium':
        return 0.66;

      case 'Weak':
        return 0.33;

      default:
        return 0.0;
    }
  }

  // ==========================================================================
  // LIFECYCLE
  // ==========================================================================

  @override
  void initState() {
    super.initState();

    debugPrint('[RESET PASSWORD] Screen initialized.');

    _passwordController.addListener(_refreshValidation);
    _confirmPasswordController.addListener(_refreshValidation);
  }

  void _refreshValidation() {
    if (!mounted) {
      return;
    }

    setState(() {});
  }

  // ==========================================================================
  // SESSION
  // ==========================================================================

  bool get _hasValidSession {
    final Session? session = _supabase.auth.currentSession;

    return session != null && !session.isExpired;
  }

  // ==========================================================================
  // UPDATE PASSWORD
  // ==========================================================================

  Future<void> _updatePassword() async {
    if (_isLoading) {
      return;
    }

    FocusScope.of(context).unfocus();

    final bool valid =
        _formKey.currentState?.validate() ?? false;

    if (!valid) {
      debugPrint(
        '[RESET PASSWORD] Password validation failed.',
      );

      return;
    }

    // ------------------------------------------------------------------------
    // CHECK RECOVERY SESSION
    // ------------------------------------------------------------------------

    if (!_hasValidSession) {
      debugPrint(
        '[RESET PASSWORD] No valid authentication session.',
      );

      await MomEaseErrorDialog.show(
        context,
        title: 'Reset Link Expired',
        message:
            'Your password reset link is invalid or expired. '
            'Please request a new reset email.',
        buttonText: 'OK',
      );

      return;
    }

    setState(() {
      _isLoading = true;
    });

    debugPrint(
      '[RESET PASSWORD] Submitting password update request.',
    );

    try {
      // ----------------------------------------------------------------------
      // UPDATE PASSWORD IN SUPABASE
      // ----------------------------------------------------------------------

      await _supabase.auth.updateUser(
        UserAttributes(
          password: _passwordController.text,
        ),
      );

      debugPrint(
        '[RESET PASSWORD] Password updated successfully.',
      );

      // ----------------------------------------------------------------------
      // CLEAR PASSWORD FIELDS
      // ----------------------------------------------------------------------

      _passwordController.clear();
      _confirmPasswordController.clear();

      // ----------------------------------------------------------------------
      // SIGN OUT RECOVERY SESSION
      // ----------------------------------------------------------------------

      await _supabase.auth.signOut();

      debugPrint(
        '[RESET PASSWORD] Recovery session signed out.',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
      });

      // ----------------------------------------------------------------------
      // SUCCESS DIALOG
      // ----------------------------------------------------------------------

      await _showSuccessDialog();
    } on AuthException catch (error) {
      debugPrint(
        '[RESET PASSWORD] Supabase error: ${error.message}',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
      });

      await MomEaseErrorDialog.show(
        context,
        title: 'Unable to Update',
        message: error.message,
        buttonText: 'OK',
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[RESET PASSWORD] Unexpected update error: '
        '${error.runtimeType}',
      );

      debugPrintStack(
        label: '[RESET PASSWORD] Update stack trace',
        stackTrace: stackTrace,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
      });

      await MomEaseErrorDialog.show(
        context,
        title: 'Unable to Update',
        message:
            'We could not update your password. '
            'Please try again.',
        buttonText: 'OK',
      );
    } finally {
      if (mounted && _isLoading) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ==========================================================================
  // SUCCESS DIALOG
  // ==========================================================================

  Future<void> _showSuccessDialog() async {
    if (!mounted) {
      return;
    }

    debugPrint(
      '[RESET PASSWORD] Showing password updated success dialog.',
    );

    await MomEaseSuccessDialog.show(
      context,
      title: 'Password Updated!',
      message:
          'Your password has been changed successfully. '
          'Please log in using your new password.',
      buttonText: 'Back to Login',
      onPressed: () {
        if (!mounted) {
          return;
        }

        debugPrint(
          '[RESET PASSWORD] Returning to Login after successful reset.',
        );

        Navigator.of(context).pushNamedAndRemoveUntil(
          '/login',
          (route) => false,
        );
      },
    );
  }

  // ==========================================================================
  // PASSWORD FIELD
  // ==========================================================================

  Widget _buildPasswordField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required bool obscureText,
    required VoidCallback onToggle,
    required String? Function(String?) validator,
    required TextInputAction textInputAction,
    VoidCallback? onSubmitted,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppStyles.inputLabel,
        ),

        const SizedBox(height: 6),

        TextFormField(
          controller: controller,
          obscureText: obscureText,
          enabled: !_isLoading,
          autocorrect: false,
          enableSuggestions: false,
          textCapitalization: TextCapitalization.none,
          keyboardType: TextInputType.visiblePassword,
          textInputAction: textInputAction,
          validator: validator,
          onFieldSubmitted: (_) {
            onSubmitted?.call();
          },
          style: AppStyles.inputText,
          decoration: AppStyles.inputDecoration(
            hintText: hint,
            prefixIcon: Icons.lock_outline_rounded,
            suffixIcon: IconButton(
              tooltip:
                  obscureText ? 'Show password' : 'Hide password',
              onPressed: _isLoading ? null : onToggle,
              icon: Icon(
                obscureText
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: AppStyles.purple,
                size: AppStyles.inputIconSize,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================================================
  // PASSWORD STRENGTH
  // ==========================================================================

  Widget _buildPasswordStrength() {
    if (_passwordController.text.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Password Strength:',
                style: AppStyles.sectionSubtitle,
              ),

              const SizedBox(width: 6),

              Text(
                _passwordStrengthLabel,
                style: AppStyles.sectionSubtitle.copyWith(
                  color: _passwordStrengthColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),

          const SizedBox(height: 7),

          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: _passwordStrengthProgress,
              minHeight: 5,
              backgroundColor:
                  AppStyles.softPurpleBackground,
              valueColor: AlwaysStoppedAnimation<Color>(
                _passwordStrengthColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // PASSWORD REQUIREMENT
  // ==========================================================================

  Widget _buildRequirement(
    String label,
    bool passed,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            passed
                ? Icons.check_circle_rounded
                : Icons.circle_outlined,
            size: 15,
            color: passed
                ? AppStyles.passwordStrong
                : AppStyles.grey,
          ),

          const SizedBox(width: 7),

          Expanded(
            child: Text(
              label,
              style: AppStyles.sectionSubtitle.copyWith(
                color:
                    passed ? AppStyles.navy : AppStyles.grey,
                fontWeight: passed
                    ? FontWeight.w600
                    : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // BUILD
  // ==========================================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: true,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final double screenWidth = constraints.maxWidth;
          final double screenHeight = constraints.maxHeight;

          final double keyboardHeight =
              MediaQuery.viewInsetsOf(context).bottom;

          final bool keyboardOpen = keyboardHeight > 0;

          // ==================================================================
          // RESPONSIVE LEVELS
          // ==================================================================

          final bool compactHeight = screenHeight < 850;
          final bool veryCompactHeight = screenHeight < 700;
          final bool narrowScreen = screenWidth < 360;

          final bool allowScrolling =
              keyboardOpen || screenHeight < 900;

          // ==================================================================
          // WIDTH
          // ==================================================================

          final double horizontalPadding =
              (screenWidth * 0.065).clamp(
            20.0,
            30.0,
          );

          final double contentMaxWidth = screenWidth >= 600
              ? AppStyles.authMaxWidth
              : screenWidth;

          // ==================================================================
          // SIZES
          // ==================================================================

          final double logoWidth =
              (screenWidth * 0.50).clamp(
            175.0,
            225.0,
          );

          final double bunnyWidth =
              (screenWidth * 0.34).clamp(
            112.0,
            145.0,
          );

          final double actualBunnyWidth =
              narrowScreen ? bunnyWidth * 0.90 : bunnyWidth;

          // ==================================================================
          // SPACING
          // ==================================================================

          final double topSpacing = veryCompactHeight
              ? 18
              : compactHeight
                  ? 24
                  : 30;

          final double logoBottomSpacing = veryCompactHeight
              ? 14
              : compactHeight
                  ? 18
                  : 24;

          final double heroHeight = veryCompactHeight
              ? 120
              : compactHeight
                  ? 132
                  : 145;

          final double formTopSpacing = veryCompactHeight
              ? 13
              : compactHeight
                  ? 17
                  : 22;

          final double fieldGap = veryCompactHeight
              ? 12
              : compactHeight
                  ? 15
                  : 18;

          final double requirementsTopSpacing =
              compactHeight ? 16 : 20;

          final double buttonTopSpacing =
              compactHeight ? 17 : 22;

          // ==================================================================
          // CONTENT
          // ==================================================================

          Widget content = ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: contentMaxWidth,
                  ),
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: topSpacing,
                      bottom: 30,
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          // ================================================
                          // LOGO
                          // ================================================

                          Center(
                            child: Image.asset(
                              _logoAsset,
                              width: logoWidth,
                              fit: BoxFit.contain,
                            ),
                          ),

                          SizedBox(
                            height: logoBottomSpacing,
                          ),

                          // ================================================
                          // HERO
                          // ================================================

                          SizedBox(
                            width: double.infinity,
                            height: heroHeight,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Align(
                                  alignment:
                                      Alignment.centerLeft,
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                      right:
                                          actualBunnyWidth * 0.70,
                                    ),
                                    child: const Column(
                                      mainAxisSize:
                                          MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Create New',
                                          style: AppStyles
                                              .pageTitleNavy,
                                        ),

                                        Text(
                                          'Password',
                                          style: AppStyles
                                              .pageTitlePink,
                                        ),

                                        SizedBox(height: 8),

                                        Text(
                                          'Create a strong password '
                                          'to keep your MomEase '
                                          'account secure.',
                                          style: AppStyles
                                              .pageSubtitle,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),

                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Image.asset(
                                    _bunnyAsset,
                                    width:
                                        actualBunnyWidth,
                                    fit: BoxFit.contain,
                                    errorBuilder:
                                        (_, _, _) {
                                      return SizedBox(
                                        width:
                                            actualBunnyWidth,
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),

                          SizedBox(
                            height: formTopSpacing,
                          ),

                          // ================================================
                          // NEW PASSWORD
                          // ================================================

                          _buildPasswordField(
                            label: 'New Password',
                            hint:
                                'Enter your new password',
                            controller:
                                _passwordController,
                            obscureText:
                                _obscurePassword,
                            textInputAction:
                                TextInputAction.next,
                            onToggle: () {
                              setState(() {
                                _obscurePassword =
                                    !_obscurePassword;
                              });
                            },
                            validator: (value) {
                              if (value == null ||
                                  value.isEmpty) {
                                return 'Please enter a new password.';
                              }

                              if (!_isPasswordValid) {
                                return 'Password must be at least 8 characters '
                                    'and contain a letter and number.';
                              }

                              return null;
                            },
                          ),

                          _buildPasswordStrength(),

                          SizedBox(height: fieldGap),

                          // ================================================
                          // CONFIRM PASSWORD
                          // ================================================

                          _buildPasswordField(
                            label:
                                'Confirm New Password',
                            hint:
                                'Confirm your new password',
                            controller:
                                _confirmPasswordController,
                            obscureText:
                                _obscureConfirmPassword,
                            textInputAction:
                                TextInputAction.done,
                            onSubmitted: _updatePassword,
                            onToggle: () {
                              setState(() {
                                _obscureConfirmPassword =
                                    !_obscureConfirmPassword;
                              });
                            },
                            validator: (value) {
                              if (value == null ||
                                  value.isEmpty) {
                                return 'Please confirm your password.';
                              }

                              if (!_passwordsMatch) {
                                return 'Passwords do not match.';
                              }

                              return null;
                            },
                          ),

                          SizedBox(
                            height:
                                requirementsTopSpacing,
                          ),

                          // ================================================
                          // REQUIREMENTS
                          // ================================================

                          const Text(
                            'Password must contain:',
                            style: AppStyles.inputLabel,
                          ),

                          const SizedBox(height: 9),

                          _buildRequirement(
                            'At least 8 characters',
                            _hasMinimumLength,
                          ),

                          _buildRequirement(
                            'At least one letter (A-Z or a-z)',
                            _hasLetter,
                          ),

                          _buildRequirement(
                            'At least one number (0-9)',
                            _hasNumber,
                          ),

                          SizedBox(
                            height: buttonTopSpacing,
                          ),

                          // ================================================
                          // UPDATE PASSWORD BUTTON
                          // ================================================

                          Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal:
                                  (screenWidth * 0.02)
                                      .clamp(
                                0.0,
                                8.0,
                              ),
                            ),
                            child: SizedBox(
                              width: double.infinity,
                              height: AppStyles
                                  .primaryButtonHeight,
                              child: DecoratedBox(
                                decoration: AppStyles
                                    .primaryButtonDecoration(),
                                child: ElevatedButton(
                                  onPressed: _isLoading
                                      ? null
                                      : _updatePassword,
                                  style: AppStyles
                                      .primaryButtonStyle(),
                                  child: _isLoading
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child:
                                              CircularProgressIndicator(
                                            strokeWidth:
                                                2.2,
                                            color:
                                                Colors.white,
                                          ),
                                        )
                                      : const Text(
                                          'Update Password',
                                          style: AppStyles
                                              .primaryButtonText,
                                        ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 14),

                          // ================================================
                          // FOOTNOTE
                          // ================================================

                          Center(
                            child: Text(
                              'Your new password will be used the next time '
                              'you log in.',
                              textAlign:
                                  TextAlign.center,
                              style: AppStyles
                                  .sectionSubtitle,
                            ),
                          ),

                          const SizedBox(height: 10),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );

          // ==================================================================
          // BACKGROUND
          // ==================================================================

          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: Image.asset(
                  _backgroundAsset,
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                  errorBuilder: (_, _, _) {
                    return const ColoredBox(
                      color: Colors.white,
                    );
                  },
                ),
              ),

              SafeArea(
                child: allowScrolling
                    ? SingleChildScrollView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior
                                .onDrag,
                        physics:
                            const ClampingScrollPhysics(),
                        child: content,
                      )
                    : content,
              ),
            ],
          );
        },
      ),
    );
  }

  // ==========================================================================
  // DISPOSE
  // ==========================================================================

  @override
  void dispose() {
    debugPrint(
      '[RESET PASSWORD] Disposing controllers.',
    );

    _passwordController.removeListener(
      _refreshValidation,
    );

    _confirmPasswordController.removeListener(
      _refreshValidation,
    );

    _passwordController.dispose();
    _confirmPasswordController.dispose();

    super.dispose();
  }
}