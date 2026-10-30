import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../utils/app_styles.dart';
import '../../widgets/snackbar.dart';
import '../terms_privacy_screen.dart';

// ============================================================
// MOMEASE - CAREGIVER REGISTRATION
//
// Roles:
// - Husband
// - Family Member
//
// Registration:
// 1. Validate form
// 2. Send details and temporary code to Supabase Auth
// 3. Database trigger validates the invitation (does not claim it)
// 4. User verifies email
// 5. First eligible verified caregiver activates the one-to-one link
//
// IMPORTANT:
// Never store passwords in public.user_accounts.
// Never validate invitation codes using client-side data.
// ============================================================

class CaregiverRegisterScreen extends StatefulWidget {
  const CaregiverRegisterScreen({super.key});

  @override
  State<CaregiverRegisterScreen> createState() =>
      _CaregiverRegisterScreenState();
}

class _CaregiverRegisterScreenState extends State<CaregiverRegisterScreen> {
  // ============================================================
  // CONTROLLERS
  // ============================================================

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _fullNameController = TextEditingController();

  final TextEditingController _emailController = TextEditingController();


  final TextEditingController _phoneController = TextEditingController();

  final TextEditingController _linkCodeController = TextEditingController();

  final TextEditingController _passwordController = TextEditingController();

  final TextEditingController _confirmPasswordController =
  TextEditingController();

  // ============================================================
  // STATE
  // ============================================================

  String _selectedRelationship = 'husband';

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  bool _acceptedTerms = false;
  bool _isLoading = false;
  bool _registrationSubmitted = false;

  String _passwordStrength = '';

  static const Duration _registrationTimeout = Duration(seconds: 35);

  // Match the existing Pregnant Woman email verification landing page.
  // This URL is already allowed in Supabase Authentication Redirect URLs.
  static const String _emailRedirectUrl =
      'https://momease-email-verification.kyooi-pb22.workers.dev/email-verified.html';

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _linkCodeController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // ============================================================
  // MESSAGES
  // ============================================================

  void _showError(String message) {
    if (!mounted) return;

    MomEaseSnackBar.showError(context, message: message);
  }

  void _showSuccess(String message) {
    if (!mounted) return;

    MomEaseSnackBar.showSuccess(context, message: message);
  }

  void _showInfo(String message) {
    if (!mounted) return;

    MomEaseSnackBar.showInfo(context, message: message);
  }

  // ============================================================
  // REGISTER CAREGIVER
  // ============================================================

  Future<void> _handleCreateAccount() async {
    if (_isLoading || _registrationSubmitted) {
      return;
    }

    FocusScope.of(context).unfocus();

    debugPrint('[CaregiverRegister] STEP 1: Validating registration form.');

    final bool formValid = _formKey.currentState?.validate() ?? false;

    if (!formValid) {
      debugPrint('[CaregiverRegister] STEP 1 FAILED: Invalid form.');
      return;
    }

    if (!_acceptedTerms) {
      _showError('Please agree to the Terms & Privacy Policy.');
      return;
    }

    final String fullName = _fullNameController.text.trim();

    final String email = _emailController.text.trim().toLowerCase();

    final String phone = _phoneController.text.trim();

    final String linkCode = _linkCodeController.text.trim();

    final String relationship = _selectedRelationship;

    final String password = _passwordController.text;

    if (!RegExp(r'^\d{6}$').hasMatch(linkCode)) {
      _showError('Please enter a valid 6-digit invitation code.');
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      debugPrint('[CaregiverRegister] STEP 2: Checking registration session.');

      final SupabaseClient supabase = Supabase.instance.client;

      if (supabase.auth.currentUser != null) {
        _showError(
          'Please log out of the current account '
              'before registering a caregiver.',
        );
        return;
      }

      debugPrint('[CaregiverRegister] STEP 3: Sending signup request.');

      // The database trigger is responsible for:
      //
      // - Checking the temporary code
      // - Checking the 15-minute expiry
      // - Checking mother's Premium status
      // - Enforcing one-to-one caregiver linking
      // - NOT claiming the invitation until email verification
      //
      // Flutter must not directly INSERT caregiver_links.

      final AuthResponse response = await supabase.auth
          .signUp(
        email: email,
        password: password,
        emailRedirectTo: _emailRedirectUrl,
        data: <String, dynamic>{
          'role': 'caregiver',
          'full_name': fullName,
          'phone_number': phone,
          'relationship': relationship,
          'caregiver_link_code': linkCode,
        },
      )
          .timeout(_registrationTimeout);

      debugPrint('[CaregiverRegister] STEP 4: Signup response received.');

      if (response.user == null) {
        throw const AuthException('Signup request was not accepted.');
      }

      if (!mounted) return;

      // Supabase can return an obfuscated response for an
      // already registered email. Therefore, receiving a
      // User object does not prove that a new link exists.
      //
      // The actual source of truth is the database trigger
      // and successful email verification.

      setState(() {
        _registrationSubmitted = true;
      });

      // Clear passwords immediately after the request.
      _passwordController.clear();
      _confirmPasswordController.clear();

      debugPrint('[CaregiverRegister] STEP 5: Registration request submitted.');

      if (response.session != null) {
        debugPrint(
          '[CaregiverRegister] A session was returned. '
              'Email confirmation settings must be checked.',
        );
      } else {
        debugPrint(
          '[CaregiverRegister] No session returned. '
              'Email confirmation may be required.',
        );
      }

      _showSuccess(
        'Registration request submitted. '
            'Please check your email to verify your account.',
      );

      await _showRegistrationDialog();
    } on AuthException catch (error, stackTrace) {
      debugPrint('[CaregiverRegister] AUTH ERROR: ${error.message}');

      debugPrintStack(
        label: '[CaregiverRegister] Authentication stack trace',
        stackTrace: stackTrace,
      );

      _showError(
        'Unable to create your account. '
            'Please check the invitation code and email, '
            'then try again.',
      );
    } on PostgrestException catch (error, stackTrace) {
      debugPrint('[CaregiverRegister] DATABASE ERROR: ${error.message}');

      debugPrint('[CaregiverRegister] DATABASE CODE: ${error.code}');

      debugPrintStack(
        label: '[CaregiverRegister] Database stack trace',
        stackTrace: stackTrace,
      );

      _showError(
        'Database verification failed. '
            'Please try again.',
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[CaregiverRegister] UNEXPECTED ERROR: '
            '${error.runtimeType}',
      );

      debugPrintStack(
        label: '[CaregiverRegister] Registration stack trace',
        stackTrace: stackTrace,
      );

      _showError(
        'Unable to register right now. '
            'Please check your connection and try again.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ============================================================
  // REGISTRATION RESULT DIALOG
  // ============================================================

  Future<void> _showRegistrationDialog() async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.mark_email_unread_outlined,
                color: Color(0xFFD91C78),
                size: 52,
              ),
              SizedBox(height: 14),
              Text(
                'Check Your Email',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF17214A),
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          content: const Text(
            'Your registration request has been submitted.\n\n'
                'If a new account was created, you will receive '
                'a verification email.\n\n'
                'Please verify your email before logging in '
                'to MomEase.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: Color(0xFF8B8793),
            ),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  if (!mounted) return;
                  _backToLogin();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppStyles.pink,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Back to Login',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                if (!mounted) return;
                // Permit a fresh signup with a corrected email while
                // the original 15-minute invitation is still valid.
                // Passwords were cleared; they must be entered again.
                setState(() {
                  _registrationSubmitted = false;
                  _emailController.clear();
                  _passwordStrength = '';
                });
                debugPrint(
                  '[CaregiverRegister] Correct-email signup requested.',
                );
                _showInfo(
                  'Enter the correct email and password to try again. '
                      'The invitation must still be valid.',
                );
              },
              child: const Text('Wrong email? Try again'),
            ),
          ],
        );
      },
    );
  }

  // ============================================================
  // NAVIGATION
  // ============================================================

  void _backToLogin() {
    FocusScope.of(context).unfocus();

    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _backToRoleSelection() {
    FocusScope.of(context).unfocus();

    Navigator.of(context).pop();
  }

  // ============================================================
  // FIELD VALIDATION
  // ============================================================

  String? _validateFullName(String? value) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Please enter your full name.';
    }

    if (text.length < 2) {
      return 'Name must contain at least 2 letters.';
    }

    if (!RegExp(r'^[A-Za-z]+(?: [A-Za-z]+)*$').hasMatch(text)) {
      return 'Use English letters (A-Z) and spaces only.';
    }

    return null;
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) {
      return 'Please enter your email address.';
    }

    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Please enter a valid email address.';
    }

    return null;
  }

  // Malaysian mobile numbers only: 01X local or +601X international.
  // Allow spaces and hyphens for readability, but validate actual digits.
  String? _validatePhone(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) {
      return 'Please enter your Malaysian mobile number.';
    }

    final compact = raw.replaceAll(RegExp(r'[\s()-]'), '');
    if (!RegExp(r'^\+?[0-9]+$').hasMatch(compact)) {
      return 'Only digits, spaces, hyphens and +60 are allowed.';
    }

    final local = compact.startsWith('+60')
        ? '0${compact.substring(3)}'
        : compact;

    // 011: 11 digits; other common mobile prefixes: 10 digits.
    // 015 allocations may use 10 or 11 digits.
    final valid = RegExp(
      r'^01(?:1[0-9]{8}|5[0-9]{7,8}|[02346789][0-9]{7})$',
    ).hasMatch(local);

    if (!valid) {
      return 'Enter a valid Malaysia mobile number (e.g. 0123456789).';
    }
    return null;
  }

  String? _validateLinkCode(String? value) {
    final code = value?.trim() ?? '';

    if (code.isEmpty) {
      return 'Please enter the caregiver link code.';
    }

    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      return 'Link code must contain exactly 6 digits.';
    }

    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';

    if (password.isEmpty) {
      return 'Please enter your password.';
    }

    if (password.length < 8) {
      return 'Password must be at least 8 characters.';
    }

    if (!RegExp(r'[A-Z]').hasMatch(password)) {
      return 'Password must include an uppercase letter.';
    }

    if (!RegExp(r'[a-z]').hasMatch(password)) {
      return 'Password must include a lowercase letter.';
    }

    if (!RegExp(r'[0-9]').hasMatch(password)) {
      return 'Password must include a number.';
    }

    if (!RegExp(r'[!@#$%^&*(),.?{}|<>_+=/-]').hasMatch(password)) {
      return 'Password must include a special character.';
    }

    return null;
  }

  String? _validateConfirmPassword(String? value) {
    final confirm = value ?? '';

    if (confirm.isEmpty) {
      return 'Please confirm your password.';
    }

    if (confirm != _passwordController.text) {
      return 'Passwords do not match.';
    }

    return null;
  }

  // ============================================================
  // PASSWORD STRENGTH
  // ============================================================

  void _updatePasswordStrength(String password) {
    if (password.isEmpty) {
      setState(() {
        _passwordStrength = '';
      });
      return;
    }

    int score = 0;

    if (password.length >= 8) score++;
    if (password.length >= 12) score++;
    if (RegExp(r'[a-z]').hasMatch(password)) score++;
    if (RegExp(r'[A-Z]').hasMatch(password)) score++;
    if (RegExp(r'[0-9]').hasMatch(password)) score++;
    if (RegExp(r'[!@#$%^&*(),.?{}|<>_+=/-]').hasMatch(password)) {
      score++;
    }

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
    if (_passwordStrength.isEmpty) {
      return const SizedBox.shrink();
    }

    double progress;
    Color strengthColor;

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
            'Use 8+ characters with uppercase, lowercase, '
                'number and special character.',
            style: AppStyles.helperText,
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: true,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final screenWidth = constraints.maxWidth;
          final screenHeight = constraints.maxHeight;

          final compactHeight = screenHeight < 850;
          final veryCompactHeight = screenHeight < 700;
          final narrowScreen = screenWidth < 360;

          final horizontalPadding = (screenWidth * 0.065).clamp(20.0, 30.0);

          final contentMaxWidth = screenWidth >= 600
              ? AppStyles.authMaxWidth
              : screenWidth;

          final logoWidth = (screenWidth * 0.50).clamp(175.0, 225.0);

          final bunnyWidth = (screenWidth * 0.34).clamp(112.0, 150.0);

          final topSpacing = veryCompactHeight
              ? 14.0
              : compactHeight
              ? 18.0
              : 24.0;

          final logoBottomSpacing = veryCompactHeight
              ? 4.0
              : compactHeight
              ? 7.0
              : 10.0;

          final headerHeight = veryCompactHeight
              ? 118.0
              : compactHeight
              ? 128.0
              : 140.0;

          final fieldGap = veryCompactHeight
              ? 7.0
              : compactHeight
              ? 9.0
              : 11.0;

          return Stack(
            fit: StackFit.expand,
            children: [
              // BACKGROUND
              Positioned.fill(
                child: Image.asset(
                  'assets/images/auth/auth_background.png',
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                ),
              ),

              // FORM CONTENT
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, safeConstraints) {
                    return SingleChildScrollView(
                      keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                      physics: const ClampingScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: safeConstraints.maxHeight,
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
                                  bottom: 26,
                                ),
                                child: Form(
                                  key: _formKey,
                                  autovalidateMode: AutovalidateMode.onUserInteraction,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      // LOGO
                                      Center(
                                        child: Image.asset(
                                          'assets/images/branding/momease_logo.png',
                                          width: logoWidth,
                                          fit: BoxFit.contain,
                                        ),
                                      ),

                                      SizedBox(height: logoBottomSpacing),

                                      // HEADER
                                      _buildHeader(
                                        bunnyWidth: bunnyWidth,
                                        headerHeight: headerHeight,
                                      ),

                                      SizedBox(
                                        height: veryCompactHeight ? 5 : 8,
                                      ),

                                      // FULL NAME
                                      _buildLabel('Full Name'),
                                      const SizedBox(height: 5),

                                      _buildTextField(
                                        controller: _fullNameController,
                                        hintText: 'Enter your full name',
                                        icon: Icons.person_outline_rounded,
                                        keyboardType: TextInputType.name,
                                        textInputAction: TextInputAction.next,
                                        validator: _validateFullName,
                                        inputFormatters: [
                                          FilteringTextInputFormatter.allow(
                                            RegExp(r'[A-Za-z ]'),
                                          ),
                                          LengthLimitingTextInputFormatter(60),
                                        ],
                                      ),

                                      SizedBox(height: fieldGap),

                                      // EMAIL
                                      _buildLabel('Email Address'),
                                      const SizedBox(height: 5),

                                      _buildTextField(
                                        controller: _emailController,
                                        hintText: 'Enter your email address',
                                        icon: Icons.mail_outline_rounded,
                                        keyboardType:
                                        TextInputType.emailAddress,
                                        textInputAction: TextInputAction.next,
                                        validator: _validateEmail,
                                      ),

                                      SizedBox(height: fieldGap),

                                      // PHONE
                                      _buildLabel('Phone Number'),
                                      const SizedBox(height: 5),

                                      _buildTextField(
                                        controller: _phoneController,
                                        hintText: 'e.g. 0123456789 or +60123456789',
                                        icon: Icons.phone_outlined,
                                        keyboardType: TextInputType.phone,
                                        textInputAction: TextInputAction.next,
                                        validator: _validatePhone,
                                        inputFormatters: [
                                          FilteringTextInputFormatter.allow(
                                            RegExp(r'[0-9+]'),
                                          ),
                                          TextInputFormatter.withFunction(
                                                (oldValue, newValue) {
                                              final value = newValue.text;
                                              final maxLength =
                                              value.startsWith('+') ? 13 : 11;
                                              if (value.length > maxLength ||
                                                  '+'.allMatches(value).length > 1 ||
                                                  (value.contains('+') &&
                                                      !value.startsWith('+'))) {
                                                return oldValue;
                                              }
                                              return newValue;
                                            },
                                          ),
                                        ],
                                      ),

                                      SizedBox(height: fieldGap),

                                      // RELATIONSHIP
                                      _buildLabel('Relationship'),
                                      const SizedBox(height: 6),

                                      _buildRelationshipSelector(
                                        narrowScreen: narrowScreen,
                                      ),

                                      SizedBox(height: fieldGap),

                                      // LINK CODE
                                      _buildLabel('Caregiver Link Code'),
                                      const SizedBox(height: 5),

                                      _buildLinkCodeField(),

                                      SizedBox(height: fieldGap),

                                      // PASSWORD
                                      _buildLabel('Password'),
                                      const SizedBox(height: 5),

                                      _buildTextField(
                                        controller: _passwordController,
                                        hintText: 'Create a password',
                                        icon: Icons.lock_outline_rounded,
                                        obscureText: _obscurePassword,
                                        textInputAction: TextInputAction.next,
                                        validator: _validatePassword,
                                        onChanged: _updatePasswordStrength,
                                        suffixIcon: IconButton(
                                          tooltip: _obscurePassword
                                              ? 'Show password'
                                              : 'Hide password',
                                          onPressed: () {
                                            setState(() {
                                              _obscurePassword =
                                              !_obscurePassword;
                                            });
                                          },
                                          icon: Icon(
                                            _obscurePassword
                                                ? Icons.visibility_off_outlined
                                                : Icons.visibility_outlined,
                                            color: AppStyles.purple,
                                            size: AppStyles.inputIconSize,
                                          ),
                                        ),
                                      ),

                                      _buildPasswordStrength(),

                                      SizedBox(height: fieldGap),

                                      // CONFIRM PASSWORD
                                      _buildLabel('Confirm Password'),
                                      const SizedBox(height: 5),

                                      _buildTextField(
                                        controller: _confirmPasswordController,
                                        hintText: 'Confirm your password',
                                        icon: Icons.lock_outline_rounded,
                                        obscureText: _obscureConfirmPassword,
                                        textInputAction: TextInputAction.done,
                                        validator: _validateConfirmPassword,
                                        onFieldSubmitted: (_) {
                                          if (!_isLoading &&
                                              !_registrationSubmitted) {
                                            _handleCreateAccount();
                                          }
                                        },
                                        suffixIcon: IconButton(
                                          tooltip: _obscureConfirmPassword
                                              ? 'Show password'
                                              : 'Hide password',
                                          onPressed: () {
                                            setState(() {
                                              _obscureConfirmPassword =
                                              !_obscureConfirmPassword;
                                            });
                                          },
                                          icon: Icon(
                                            _obscureConfirmPassword
                                                ? Icons.visibility_off_outlined
                                                : Icons.visibility_outlined,
                                            color: AppStyles.purple,
                                            size: AppStyles.inputIconSize,
                                          ),
                                        ),
                                      ),

                                      SizedBox(height: compactHeight ? 7 : 9),

                                      // TERMS
                                      _buildTermsRow(),

                                      SizedBox(height: compactHeight ? 9 : 12),

                                      // CREATE ACCOUNT
                                      Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: (screenWidth * 0.02)
                                              .clamp(0.0, 8.0),
                                        ),
                                        child: _buildCreateAccountButton(),
                                      ),

                                      SizedBox(height: compactHeight ? 8 : 11),

                                      // LOGIN
                                      _buildLoginRow(),

                                      const SizedBox(height: 4),

                                      _buildBackButton(),

                                      const SizedBox(height: 20),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader({
    required double bunnyWidth,
    required double headerHeight,
  }) {
    return SizedBox(
      width: double.infinity,
      height: headerHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: EdgeInsets.only(right: bunnyWidth * 0.68),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Create Caregiver',
                      maxLines: 1,
                      style: AppStyles.pageTitleNavy,
                    ),
                  ),
                  const Text('Account', style: AppStyles.pageTitlePink),
                  const SizedBox(height: 8),
                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Join MomEase to support your loved one ♥',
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
              'assets/images/bunny/bunny_with_note.png',
              width: bunnyWidth,
              fit: BoxFit.contain,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // LABEL AND TEXT FIELD
  // ============================================================

  Widget _buildLabel(String text) {
    return Text(text, style: AppStyles.inputLabel);
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    required String? Function(String?) validator,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    bool obscureText = false,
    Widget? suffixIcon,
    ValueChanged<String>? onFieldSubmitted,
    ValueChanged<String>? onChanged,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      obscureText: obscureText,
      validator: validator,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      onFieldSubmitted: onFieldSubmitted,
      onChanged: onChanged,
      inputFormatters: inputFormatters,
      autocorrect: false,
      enabled: !_isLoading && !_registrationSubmitted,
      style: AppStyles.inputText,
      decoration: AppStyles.inputDecoration(
        hintText: hintText,
        prefixIcon: icon,
        suffixIcon: suffixIcon,
      ),
    );
  }

  // ============================================================
  // RELATIONSHIP SELECTOR
  // ============================================================

  Widget _buildRelationshipSelector({required bool narrowScreen}) {
    if (narrowScreen) {
      return Column(
        children: [
          _buildRelationshipButton(
            value: 'husband',
            text: 'Husband',
            icon: Icons.favorite_border_rounded,
          ),
          const SizedBox(height: 8),
          _buildRelationshipButton(
            value: 'family_member',
            text: 'Family Member',
            icon: Icons.people_outline_rounded,
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: _buildRelationshipButton(
            value: 'husband',
            text: 'Husband',
            icon: Icons.favorite_border_rounded,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildRelationshipButton(
            value: 'family_member',
            text: 'Family Member',
            icon: Icons.people_outline_rounded,
          ),
        ),
      ],
    );
  }

  Widget _buildRelationshipButton({
    required String value,
    required String text,
    required IconData icon,
  }) {
    final bool selected = _selectedRelationship == value;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: (_isLoading || _registrationSubmitted)
            ? null
            : () {
          setState(() {
            _selectedRelationship = value;
          });
        },
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 170),
          width: double.infinity,
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: selected
                ? AppStyles.softPinkBackground
                : Colors.white.withValues(alpha: 0.70),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? const Color(0xFFFFA7C9)
                  : const Color(0xFFD9CCF6),
              width: selected ? 1.2 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? AppStyles.pink : AppStyles.purple,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text,
                    maxLines: 1,
                    style: AppStyles.textButton.copyWith(
                      color: selected ? AppStyles.pink : AppStyles.purple,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // TEMPORARY INVITATION CODE
  // ============================================================

  Widget _buildLinkCodeField() {
    return TextFormField(
      controller: _linkCodeController,
      enabled: !_isLoading && !_registrationSubmitted,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      maxLength: 6,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(6),
      ],
      validator: _validateLinkCode,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      autocorrect: false,
      style: AppStyles.inputText.copyWith(letterSpacing: 1),
      decoration:
      AppStyles.inputDecoration(
        hintText: 'Enter 6-digit link code',
        prefixIcon: Icons.link_rounded,
      ).copyWith(
        counterText: '',
        helperText: '6 digits • valid for 15 minutes; verified during registration',
        helperStyle: AppStyles.helperText,
        helperMaxLines: 2,
      ),
    );
  }

  // ============================================================
  // TERMS AND PRIVACY
  // ============================================================

  Widget _buildTermsRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 25,
          height: 25,
          child: Checkbox(
            value: _acceptedTerms,
            onChanged: (_isLoading || _registrationSubmitted)
                ? null
                : (value) {
              setState(() {
                _acceptedTerms = value ?? false;
              });
            },
            activeColor: AppStyles.pink,
            checkColor: Colors.white,
            side: const BorderSide(color: Color(0xFFFF9BC4), width: 1.2),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(3),
            ),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 3,
            runSpacing: 2,
            children: [
              const Text('I agree to the', style: AppStyles.termsText),
              InkWell(
                onTap: () {
                  FocusScope.of(context).unfocus();

                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const TermsPrivacyScreen(),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 3,
                  ),
                  child: Text(
                    'Terms & Privacy Policy',
                    style: AppStyles.termsAction.copyWith(
                      decoration: TextDecoration.underline,
                      decorationColor: AppStyles.purple,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ============================================================
  // CREATE ACCOUNT BUTTON
  // ============================================================

  Widget _buildCreateAccountButton() {
    return SizedBox(
      width: double.infinity,
      height: AppStyles.primaryButtonHeight,
      child: DecoratedBox(
        decoration: AppStyles.primaryButtonDecoration(),
        child: ElevatedButton(
          onPressed: (_isLoading || _registrationSubmitted)
              ? null
              : _handleCreateAccount,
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
            _registrationSubmitted
                ? 'Check Your Email'
                : 'Create Account',
            style: AppStyles.primaryButtonText,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // LOGIN AND BACK
  // ============================================================

  Widget _buildLoginRow() {
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        children: [
          const Text('Already have an account?', style: AppStyles.bottomText),
          InkWell(
            onTap: _backToLogin,
            borderRadius: BorderRadius.circular(8),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 2, vertical: 5),
              child: Text('Log In', style: AppStyles.bottomAction),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackButton() {
    return Center(
      child: InkWell(
        onTap: _backToRoleSelection,
        borderRadius: BorderRadius.circular(8),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          child: Text('Back', style: AppStyles.textButton),
        ),
      ),
    );
  }
}
