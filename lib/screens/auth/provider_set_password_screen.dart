import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/auth_service.dart';
import '../../utils/app_styles.dart';
import '../../widgets/success_dialog.dart';
import '../../widgets/error_dialog.dart';

class ProviderSetPasswordScreen extends StatefulWidget {
  final Future<void> Function() onPasswordSet;
  const ProviderSetPasswordScreen({super.key, required this.onPasswordSet});
  @override
  State<ProviderSetPasswordScreen> createState() =>
      _ProviderSetPasswordScreenState();
}

class _ProviderSetPasswordScreenState extends State<ProviderSetPasswordScreen> {
  // ===============================================================
  // SERVICES
  // ===============================================================
  final AuthService _authService = AuthService();
  // ===============================================================
  // FORM
  // ===============================================================
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  // ===============================================================
  // STATE
  // ===============================================================
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  bool _isCompleted = false;
  bool _passwordUpdated = false;
  String _passwordStrength = '';
  // ===============================================================
  // COLORS
  // ===============================================================
  static const Color _pink = Color(0xFFF52E91);
  static const Color _darkPink = Color(0xFFD91C78);
  static const Color _navy = Color(0xFF252947);
  // ===============================================================
  // INIT
  // ===============================================================
  @override
  void initState() {
    super.initState();
    debugPrint('[ProviderSetPasswordScreen] Screen initialized.');
  }

  // ===============================================================
  // DISPOSE
  // ===============================================================
  @override
  void dispose() {
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    debugPrint('[ProviderSetPasswordScreen] Screen disposed.');
    super.dispose();
  }

  // ===============================================================
  // VALIDATION
  // ===============================================================
  String? _validateNewPassword(String? value) {
    final String password = value ?? '';
    if (password.isEmpty) {
      return 'Please enter your new password.';
    }
    if (password.length < 8) {
      return 'Password must be at least 8 characters.';
    }
    if (!RegExp(r'[A-Z]').hasMatch(password)) {
      return 'Include at least one uppercase letter.';
    }
    if (!RegExp(r'[a-z]').hasMatch(password)) {
      return 'Include at least one lowercase letter.';
    }
    if (!RegExp(r'[0-9]').hasMatch(password)) {
      return 'Include at least one number.';
    }
    return null;
  }

  String? _validateConfirmPassword(String? value) {
    final String confirmPassword = value ?? '';
    if (confirmPassword.isEmpty) {
      return 'Please confirm your new password.';
    }
    if (confirmPassword != _newPasswordController.text) {
      return 'Passwords do not match.';
    }
    return null;
  }

  // ===============================================================
  // SET PASSWORD
  // ===============================================================
  Future<void> _handleSetPassword() async {
    if (_isLoading || _isCompleted) {
      return;
    }
    FocusScope.of(context).unfocus();
    final bool isValid =
        _passwordUpdated || (_formKey.currentState?.validate() ?? false);
    if (!isValid) {
      debugPrint('[ProviderSetPasswordScreen] Password validation failed.');
      return;
    }
    // -------------------------------------------------------------
    // CHECK AUTHENTICATED SESSION
    // -------------------------------------------------------------
    final Session? session = _authService.currentSession;
    if (session == null) {
      debugPrint(
        '[ProviderSetPasswordScreen] '
        'Password setup denied: no authenticated session.',
      );
      if (!mounted) return;
      await MomEaseErrorDialog.show(
        context,
        message:
            'Your invitation session is missing or expired. '
            'Please open your invitation email again.',
      );
      return;
    }
    setState(() {
      _isLoading = true;
    });
    debugPrint('[ProviderSetPasswordScreen] Starting password setup.');
    try {
      // -----------------------------------------------------------
      // UPDATE PASSWORD IN SUPABASE AUTH
      // -----------------------------------------------------------
      if (!_passwordUpdated) {
        final UserResponse response = await _authService.updatePassword(
          newPassword: _newPasswordController.text,
        );
        if (response.user == null) {
          throw const AuthException('Password update did not return a user.');
        }
        _passwordUpdated = true;
        debugPrint('[ProviderSetPasswordScreen] Provider password saved.');
      }
      // Activate the account only after saving the password.
      // If activation fails, the user can retry without resetting it.
      debugPrint('[ProviderSetPasswordScreen] Requesting provider activation.');
      await _authService.activateProviderAccount();
      debugPrint('[ProviderSetPasswordScreen] Provider activation confirmed.');
      if (!mounted) return;
      setState(() {
        _isCompleted = true;
      });
      // -----------------------------------------------------------
      // SUCCESS FEEDBACK
      // -----------------------------------------------------------
      await MomEaseSuccessDialog.show(
        context,
        message:
            'Your Provider account has been activated successfully! '
            'You can now log in to MomEase.',
      );
      if (!mounted) return;
      // -----------------------------------------------------------
      // RETURN TO LOGIN
      // -----------------------------------------------------------
      debugPrint(
        '[ProviderSetPasswordScreen] '
        'Completing Provider password setup.',
      );
      await widget.onPasswordSet();
    } on AuthException catch (error) {
      debugPrint(
        '[ProviderSetPasswordScreen] '
        'Supabase password setup failed: ${error.message}',
      );
      if (!mounted) return;
      await MomEaseErrorDialog.show(
        context,
        message: _passwordUpdated
            ? 'Your password was saved, but account activation could not be '
                  'confirmed. Please tap Retry Activation.'
            : _friendlyError(error),
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[ProviderSetPasswordScreen] '
        'Unexpected password setup error: $error',
      );
      debugPrintStack(
        label: '[ProviderSetPasswordScreen] Password setup stack trace',
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      await MomEaseErrorDialog.show(
        context,
        message: _isCompleted
            ? 'Your account was activated, but we could not return '
                  'to the login screen.'
            : _passwordUpdated
            ? 'Your password was saved, but account activation could not '
                  'be confirmed. Please tap Retry Activation.'
            : 'Unable to set your password. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ===============================================================
  // FRIENDLY ERROR
  // ===============================================================
  String _friendlyError(AuthException error) {
    final String message = error.message.toLowerCase();
    if (message.contains('expired') ||
        message.contains('invalid token') ||
        message.contains('session')) {
      return 'Your invitation link has expired or is invalid. '
          'Please request a new invitation.';
    }
    if (message.contains('same password') ||
        message.contains('different from the old')) {
      return 'Please choose a different password.';
    }
    if (message.contains('weak password') ||
        message.contains('password should')) {
      return 'Please choose a stronger password.';
    }
    return 'Unable to set your password. Please try again.';
  }

  // ===============================================================
  // PASSWORD FIELD
  // ===============================================================
  Widget _buildPasswordField({
    required TextEditingController controller,
    required String hintText,
    required bool obscureText,
    required VoidCallback onToggleVisibility,
    required String? Function(String?) validator,
    ValueChanged<String>? onChanged,
    TextInputAction textInputAction = TextInputAction.next,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      textInputAction: textInputAction,
      validator: validator,
      onChanged: onChanged,
      autocorrect: false,
      enableSuggestions: false,
      style: AppStyles.inputText,
      decoration: AppStyles.inputDecoration(
        hintText: hintText,
        prefixIcon: Icons.lock_outline_rounded,
        suffixIcon: IconButton(
          tooltip: obscureText ? 'Show password' : 'Hide password',
          onPressed: onToggleVisibility,
          icon: Icon(
            obscureText
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            color: AppStyles.purple,
            size: AppStyles.inputIconSize,
          ),
        ),
      ),
    );
  }

  // ===============================================================
  // PASSWORD REQUIREMENTS
  // ===============================================================
  // Same password-strength scoring and appearance as Pregnant Register.
  // This is local to Provider Set Password; no extra Dart file is needed.
  void _updatePasswordStrength(String password) {
    if (password.isEmpty) {
      setState(() => _passwordStrength = '');
      return;
    }

    int score = 0;
    if (password.length >= 8) score++;
    if (password.length >= 12) score++;
    if (RegExp(r'[a-z]').hasMatch(password)) score++;
    if (RegExp(r'[A-Z]').hasMatch(password)) score++;
    if (RegExp(r'[0-9]').hasMatch(password)) score++;
    if (RegExp(r'[!@#$%^&*(),.?{}|<>_+=/-]').hasMatch(password)) score++;

    setState(() {
      if (score <= 3) {
        _passwordStrength = 'Weak';
      } else if (score <= 5) {
        _passwordStrength = 'Medium';
      } else {
        _passwordStrength = 'Strong';
      }
    });
  }

  Widget _buildPasswordStrength() {
    if (_passwordStrength.isEmpty) return const SizedBox.shrink();

    final double progress;
    final Color strengthColor;
    switch (_passwordStrength) {
      case 'Strong':
        progress = 1.0;
        strengthColor = AppStyles.passwordStrong;
        break;
      case 'Medium':
        progress = 0.66;
        strengthColor = AppStyles.passwordMedium;
        break;
      default:
        progress = 0.33;
        strengthColor = AppStyles.passwordWeak;
    }

    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: AppStyles.softPurple,
              valueColor: AlwaysStoppedAnimation<Color>(strengthColor),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Password strength: $_passwordStrength',
            style: AppStyles.helperText.copyWith(
              color: strengthColor,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          const Text(
            'Use 8+ characters with uppercase, lowercase, number and special character.',
            style: AppStyles.helperText,
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordRequirements() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: const [
        Text(
          'Password must contain:',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: _navy,
          ),
        ),
        SizedBox(height: 5),
        Text(
          '• At least 8 characters\n'
          '• One uppercase letter (A-Z)\n'
          '• One lowercase letter (a-z)\n'
          '• One number (0-9)',
          style: TextStyle(
            fontSize: 11,
            height: 1.55,
            color: Color(0xFF77748A),
          ),
        ),
      ],
    );
  }

  // ===============================================================
  // SET PASSWORD BUTTON
  // ===============================================================
  Widget _buildSetPasswordButton() {
    return SizedBox(
      width: double.infinity,
      height: AppStyles.primaryButtonHeight,
      child: DecoratedBox(
        decoration: AppStyles.primaryButtonDecoration(),
        child: ElevatedButton(
          onPressed: (_isLoading || _isCompleted) ? null : _handleSetPassword,
          style: AppStyles.primaryButtonStyle(),
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  _passwordUpdated ? 'Retry Activation' : 'Set Password',
                  style: AppStyles.primaryButtonText,
                ),
        ),
      ),
    );
  }

  // ===============================================================
  // BUILD
  // ===============================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: true,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final double screenWidth = constraints.maxWidth;
          final double horizontalPadding = (screenWidth * 0.065).clamp(
            20.0,
            30.0,
          );
          final double logoWidth = (screenWidth * 0.50).clamp(175.0, 225.0);
          final double bunnyWidth = (screenWidth * 0.37).clamp(120.0, 160.0);
          return Stack(
            fit: StackFit.expand,
            children: [
              // ---------------------------------------------------
              // BACKGROUND
              // ---------------------------------------------------
              Positioned.fill(
                child: Image.asset(
                  'assets/images/auth_background.png',
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                ),
              ),
              // ---------------------------------------------------
              // CONTENT
              // ---------------------------------------------------
              SafeArea(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Padding(
                        padding: const EdgeInsets.only(top: 24, bottom: 32),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // -----------------------------------
                              // LOGO
                              // -----------------------------------
                              Center(
                                child: Image.asset(
                                  'assets/images/momease_logo.png',
                                  width: logoWidth,
                                  fit: BoxFit.contain,
                                ),
                              ),
                              const SizedBox(height: 20),
                              // -----------------------------------
                              // HEADER + BUNNY
                              // -----------------------------------
                              SizedBox(
                                height: 150,
                                child: Stack(
                                  children: [
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: Padding(
                                        padding: EdgeInsets.only(
                                          right: bunnyWidth * 0.65,
                                        ),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'Set Your',
                                              style: AppStyles.pageTitleNavy,
                                            ),
                                            const Text(
                                              'Password',
                                              style: AppStyles.pageTitlePink,
                                            ),
                                            const SizedBox(height: 8),
                                            const FittedBox(
                                              fit: BoxFit.scaleDown,
                                              alignment: Alignment.centerLeft,
                                              child: Text(
                                                'Welcome to MomEase ♥',
                                                maxLines: 1,
                                                style: AppStyles.pageSubtitle,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      right: 0,
                                      bottom: 0,
                                      child: Image.asset(
                                        'assets/images/bunny_with_note.png',
                                        width: bunnyWidth,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),
                              // -----------------------------------
                              // DESCRIPTION
                              // -----------------------------------
                              const Text(
                                'Create a secure password to activate '
                                'your MomEase Provider account.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.5,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF77748A),
                                ),
                              ),
                              const SizedBox(height: 24),
                              // -----------------------------------
                              // NEW PASSWORD
                              // -----------------------------------
                              const Text(
                                'New Password',
                                style: AppStyles.inputLabel,
                              ),
                              const SizedBox(height: 7),
                              _buildPasswordField(
                                controller: _newPasswordController,
                                hintText: 'Enter your new password',
                                obscureText: _obscureNewPassword,
                                onToggleVisibility: () {
                                  setState(() {
                                    _obscureNewPassword = !_obscureNewPassword;
                                  });
                                },
                                validator: _validateNewPassword,
                                onChanged: _updatePasswordStrength,
                              ),
                              _buildPasswordStrength(),
                              const SizedBox(height: 16),
                              // -----------------------------------
                              // CONFIRM PASSWORD
                              // -----------------------------------
                              const Text(
                                'Confirm Password',
                                style: AppStyles.inputLabel,
                              ),
                              const SizedBox(height: 7),
                              _buildPasswordField(
                                controller: _confirmPasswordController,
                                hintText: 'Confirm your new password',
                                obscureText: _obscureConfirmPassword,
                                onToggleVisibility: () {
                                  setState(() {
                                    _obscureConfirmPassword =
                                        !_obscureConfirmPassword;
                                  });
                                },
                                validator: _validateConfirmPassword,
                                textInputAction: TextInputAction.done,
                              ),
                              const SizedBox(height: 15),
                              // -----------------------------------
                              // PASSWORD REQUIREMENTS
                              // -----------------------------------
                              _buildPasswordRequirements(),
                              const SizedBox(height: 25),
                              // -----------------------------------
                              // SET PASSWORD BUTTON
                              // -----------------------------------
                              _buildSetPasswordButton(),
                              const SizedBox(height: 16),
                              // -----------------------------------
                              // FOOTER
                              // -----------------------------------
                              const Center(
                                child: Text(
                                  'Your password is securely managed '
                                  'by MomEase Authentication.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    height: 1.5,
                                    color: Color(0xFF9994A3),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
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
