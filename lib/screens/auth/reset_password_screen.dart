
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  // ============================================================
  // MOM EASE COLORS
  // ============================================================

  static const Color _navy = Color(0xFF172052);
  static const Color _pink = Color(0xFFD91C78);
  static const Color _lightPink = Color(0xFFFFF1F7);
  static const Color _purple = Color(0xFF9D63D8);
  static const Color _grey = Color(0xFF85829B);
  static const Color _border = Color(0xFFF2DCE9);

  // ============================================================
  // CONTROLLERS
  // ============================================================

  final _formKey = GlobalKey<FormState>();

  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final SupabaseClient _supabase = Supabase.instance.client;

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;

  // ============================================================
  // PASSWORD VALIDATION
  // ============================================================

  bool get _hasMinimumLength =>
      _passwordController.text.length >= 8;

  bool get _hasLetter =>
      RegExp(r'[A-Za-z]').hasMatch(_passwordController.text);

  bool get _hasNumber =>
      RegExp(r'[0-9]').hasMatch(_passwordController.text);

  bool get _passwordsMatch =>
      _passwordController.text.isNotEmpty &&
      _passwordController.text ==
          _confirmPasswordController.text;

  bool get _isPasswordValid =>
      _hasMinimumLength && _hasLetter && _hasNumber;

  @override
  void initState() {
    super.initState();

    debugPrint('[RESET PASSWORD] Screen initialized.');

    _passwordController.addListener(_refreshValidation);
    _confirmPasswordController.addListener(_refreshValidation);
  }

  void _refreshValidation() {
    if (mounted) {
      setState(() {});
    }
  }

  // ============================================================
  // CHECK SESSION
  // ============================================================

  bool get _hasValidSession {
    final session = _supabase.auth.currentSession;

    return session != null && !session.isExpired;
  }

  // ============================================================
  // RESET PASSWORD
  // ============================================================

  Future<void> _updatePassword() async {
    if (_isLoading) return;

    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      debugPrint(
        '[RESET PASSWORD] Password validation failed.',
      );
      return;
    }

    if (!_hasValidSession) {
      debugPrint(
        '[RESET PASSWORD] No valid authentication session.',
      );

      _showMessage(
        'Your password reset link is invalid or expired. '
        'Please request a new reset email.',
        isError: true,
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
      await _supabase.auth.updateUser(
        UserAttributes(
          password: _passwordController.text,
        ),
      );

      debugPrint(
        '[RESET PASSWORD] Password updated successfully.',
      );

      // Clear sensitive text after successful update.
      _passwordController.clear();
      _confirmPasswordController.clear();

      // Sign out the recovery session so the user can
      // log in again with the newly created password.
      await _supabase.auth.signOut();

      debugPrint(
        '[RESET PASSWORD] Recovery session signed out.',
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      await _showSuccessDialog();
    } on AuthException catch (error) {
      debugPrint(
        '[RESET PASSWORD] Supabase error: ${error.message}',
      );

      if (!mounted) return;

      _showMessage(
        error.message,
        isError: true,
      );
    } catch (error) {
      debugPrint(
        '[RESET PASSWORD] Unexpected update error: '
        '${error.runtimeType}',
      );

      if (!mounted) return;

      _showMessage(
        'Unable to update your password. '
        'Please try again.',
        isError: true,
      );
    } finally {
      if (mounted && _isLoading) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ============================================================
  // MESSAGES
  // ============================================================

  void _showMessage(
    String message, {
    bool isError = false,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: isError ? _navy : _pink,
          duration: const Duration(seconds: 4),
        ),
      );
  }

  Future<void> _showSuccessDialog() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          contentPadding: const EdgeInsets.fromLTRB(
            24,
            28,
            24,
            12,
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 70,
                height: 70,
                decoration: const BoxDecoration(
                  color: _lightPink,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  color: _pink,
                  size: 46,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Password Updated!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _navy,
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Your password has been changed successfully. '
                'Please log in using your new password.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _grey,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();

                    // This screen is expected to be opened
                    // above the existing authentication flow.
                    if (Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    } else {
                      Navigator.of(context).pushNamedAndRemoveUntil(
                        '/login',
                        (route) => false,
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _pink,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'Back to Login',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ============================================================
  // PASSWORD INPUT
  // ============================================================

  Widget _buildPasswordField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required bool obscureText,
    required VoidCallback onToggle,
    required String? Function(String?) validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: _navy,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 9),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          enabled: !_isLoading,
          autocorrect: false,
          enableSuggestions: false,
          textCapitalization: TextCapitalization.none,
          keyboardType: TextInputType.visiblePassword,
          textInputAction: TextInputAction.next,
          validator: validator,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              color: _grey,
              fontSize: 13,
            ),
            prefixIcon: const Icon(
              Icons.lock_outline_rounded,
              color: _grey,
              size: 21,
            ),
            suffixIcon: IconButton(
              tooltip: obscureText
                  ? 'Show password'
                  : 'Hide password',
              onPressed: onToggle,
              icon: Icon(
                obscureText
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: _grey,
                size: 21,
              ),
            ),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 17,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: _border,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: _border,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: _pink,
                width: 1.6,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: Colors.redAccent,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: Colors.redAccent,
                width: 1.6,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // REQUIREMENT ROW
  // ============================================================

  Widget _buildRequirement(
    String label,
    bool passed,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(
            passed
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            size: 17,
            color: passed ? Colors.green : _grey,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: passed ? _navy : _grey,
                fontSize: 12.5,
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

  // ============================================================
  // MAIN UI
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8FB),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: _navy,
            size: 20,
          ),
          onPressed: _isLoading
              ? null
              : () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            24,
            12,
            24,
            32,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 440,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 12),

                    // MOM EASE HEADER
                    Center(
                      child: Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFFFFD7EA),
                              Color(0xFFEFE1FF),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius:
                              BorderRadius.circular(28),
                        ),
                        child: const Icon(
                          Icons.lock_reset_rounded,
                          size: 46,
                          color: _pink,
                        ),
                      ),
                    ),

                    const SizedBox(height: 25),

                    const Text(
                      'Create New Password',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _navy,
                        fontSize: 27,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),

                    const SizedBox(height: 12),

                    const Text(
                      'Create a strong password to keep '
                      'your MomEase account secure.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _grey,
                        fontSize: 14,
                        height: 1.55,
                      ),
                    ),

                    const SizedBox(height: 32),

                    // PASSWORD CARD
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius:
                            BorderRadius.circular(25),
                        border: Border.all(
                          color: _border,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _purple.withValues(
                              alpha: 0.07,
                            ),
                            blurRadius: 25,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.stretch,
                        children: [
                          _buildPasswordField(
                            label: 'New Password',
                            hint: 'Enter your new password',
                            controller: _passwordController,
                            obscureText: _obscurePassword,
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
                                return 'Please meet all password requirements.';
                              }

                              return null;
                            },
                          ),

                          const SizedBox(height: 22),

                          _buildPasswordField(
                            label: 'Confirm New Password',
                            hint: 'Re-enter your new password',
                            controller:
                                _confirmPasswordController,
                            obscureText:
                                _obscureConfirmPassword,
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

                          const SizedBox(height: 24),

                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: _lightPink,
                              borderRadius:
                                  BorderRadius.circular(16),
                            ),
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                const Row(
                                  children: [
                                    Icon(
                                      Icons.shield_outlined,
                                      color: _pink,
                                      size: 19,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'Password Requirements',
                                      style: TextStyle(
                                        color: _navy,
                                        fontSize: 13,
                                        fontWeight:
                                            FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 14),

                                _buildRequirement(
                                  'At least 8 characters',
                                  _hasMinimumLength,
                                ),

                                _buildRequirement(
                                  'Contains a letter',
                                  _hasLetter,
                                ),

                                _buildRequirement(
                                  'Contains a number',
                                  _hasNumber,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 26),

                    // UPDATE BUTTON
                    SizedBox(
                      height: 54,
                      child: ElevatedButton(
                        onPressed:
                            _isLoading ? null : _updatePassword,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _pink,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor:
                              _pink.withValues(alpha: 0.5),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(17),
                          ),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                width: 23,
                                height: 23,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Update Password',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),

                    const SizedBox(height: 18),

                    const Text(
                      'Your new password will be used '
                      'the next time you log in.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _grey,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 25),

                    Center(
                      child: Text(
                        'Made with care by MomEase',
                        style: TextStyle(
                          color: _pink.withValues(alpha: 0.8),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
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
    );
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    debugPrint('[RESET PASSWORD] Disposing controllers.');

    _passwordController.removeListener(_refreshValidation);
    _confirmPasswordController.removeListener(_refreshValidation);

    _passwordController.dispose();
    _confirmPasswordController.dispose();

    super.dispose();
  }
}
