import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/address_suggestion.dart';

import '../../utils/app_styles.dart';

import '../../widgets/address_autocomplete_field.dart';

class ProviderRegisterScreen extends StatefulWidget {
  const ProviderRegisterScreen({super.key});

  @override
  State<ProviderRegisterScreen> createState() => _ProviderRegisterScreenState();
}

class _ProviderRegisterScreenState extends State<ProviderRegisterScreen> {
  // ==========================================================================

  // STEP

  // ==========================================================================

  int _currentStep = 0;

  static const int _totalSteps = 3;

  // ==========================================================================

  // FORM KEYS

  // ==========================================================================

  final GlobalKey<FormState> _centreFormKey = GlobalKey<FormState>();

  final GlobalKey<FormState> _accountFormKey = GlobalKey<FormState>();

  // ==========================================================================

  // CENTRE INFORMATION CONTROLLERS

  // ==========================================================================

  final TextEditingController _centreNameController = TextEditingController();

  final TextEditingController _addressController = TextEditingController();

  final TextEditingController _cityController = TextEditingController();

  final TextEditingController _stateController = TextEditingController();

  final TextEditingController _postcodeController = TextEditingController();

  // ==========================================================================

  // CONTACT & ACCOUNT CONTROLLERS

  // ==========================================================================

  final TextEditingController _contactNameController = TextEditingController();

  final TextEditingController _emailController = TextEditingController();

  final TextEditingController _phoneController = TextEditingController();

  final TextEditingController _passwordController = TextEditingController();

  final TextEditingController _confirmPasswordController =
      TextEditingController();

  // ==========================================================================

  // STATE

  // ==========================================================================

  bool _obscurePassword = true;

  bool _obscureConfirmPassword = true;

  bool _acceptedTerms = false;

  bool _isLoading = false;

  String _passwordStrength = '';

  // ==========================================================================

  // SCROLL

  // ==========================================================================

  final ScrollController _scrollController = ScrollController();

  // ==========================================================================

  // DISPOSE

  // ==========================================================================

  @override
  void dispose() {
    _centreNameController.dispose();

    _addressController.dispose();

    _cityController.dispose();

    _stateController.dispose();

    _postcodeController.dispose();

    _contactNameController.dispose();

    _emailController.dispose();

    _phoneController.dispose();

    _passwordController.dispose();

    _confirmPasswordController.dispose();

    _scrollController.dispose();

    super.dispose();
  }

  // ==========================================================================

  // NEXT

  // ==========================================================================

  void _handleNext() {
    FocusScope.of(context).unfocus();

    if (_currentStep == 0) {
      final bool valid = _centreFormKey.currentState?.validate() ?? false;

      if (!valid) {
        return;
      }

      setState(() {
        _currentStep = 1;
      });

      _scrollToTop();

      return;
    }

    if (_currentStep == 1) {
      final bool valid = _accountFormKey.currentState?.validate() ?? false;

      if (!valid) {
        return;
      }

      setState(() {
        _currentStep = 2;
      });

      _scrollToTop();
    }
  }

  // ==========================================================================

  // BACK

  // ==========================================================================

  void _handleBack() {
    FocusScope.of(context).unfocus();

    if (_currentStep > 0) {
      setState(() {
        _currentStep--;
      });

      _scrollToTop();

      return;
    }

    Navigator.of(context).pop();
  }

  // ==========================================================================

  // EDIT STEP

  // ==========================================================================

  void _goToStep(int step) {
    if (step < 0 || step >= _totalSteps) {
      return;
    }

    setState(() {
      _currentStep = step;
    });

    _scrollToTop();
  }

  // ==========================================================================

  // ADDRESS SELECTION

  // ==========================================================================

  void _handleAddressSelected(AddressSuggestion suggestion) {
    setState(() {
      _addressController.text = suggestion.address.isNotEmpty
          ? suggestion.address
          : suggestion.displayName;

      _cityController.text = suggestion.city;

      _stateController.text = suggestion.state;

      _postcodeController.text = suggestion.postcode;
    });
  }

  // ==========================================================================

  // SCROLL TO TOP

  // ==========================================================================

  void _scrollToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) {
        return;
      }

      _scrollController.animateTo(
        0,

        duration: const Duration(milliseconds: 250),

        curve: Curves.easeOut,
      );
    });
  }

  // ==========================================================================

  // CREATE ACCOUNT

  // ==========================================================================

  Future<void> _handleCreateAccount() async {
    FocusScope.of(context).unfocus();

    if (_isLoading) {
      return;
    }

    if (!_acceptedTerms) {
      _showMessage('Please agree to the Terms & Privacy Policy.');

      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // ======================================================================

      // SUPABASE REGISTRATION

      //

      // This will later be connected through:

      //

      // ProviderRegisterScreen

      //          ↓

      // AuthController

      //          ↓

      // AuthService

      //          ↓

      // Supabase Auth / Database

      //

      // Account role:

      // confinement_provider

      //

      // user_accounts:

      // full_name     -> contact person

      // email         -> contact email

      // phone_number  -> contact number

      // role          -> confinement_provider

      //

      // ConfinementCentre:

      // centreName

      // address

      // phoneNumber

      // providerUserID

      //

      // Password belongs ONLY to Supabase Auth.

      //

      // IMPORTANT:

      // City / State / Postcode support address entry in the UI.

      // The current ERD stores the centre location in the single

      // ConfinementCentre.address field, so these values must not

      // become new database columns unless the ERD is changed.

      // When persistence is connected, store a complete formatted

      // address in ConfinementCentre.address.

      // ======================================================================

      await Future<void>.delayed(const Duration(milliseconds: 350));

      if (!mounted) {
        return;
      }

      _showMessage(
        'Recovery Centre registration will be connected to Supabase next.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ==========================================================================

  // MESSAGE

  // ==========================================================================

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  // ==========================================================================

  // VALIDATORS

  // ==========================================================================

  String? _requiredValidator(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter $fieldName.';
    }
    return null;
  }

  String? _validateCentreName(String? value) {
    final String text = value?.trim() ?? '';
    if (text.isEmpty) {
      return 'Please enter centre name.';
    }
    if (text.length < 2) {
      return 'Please enter a valid centre name.';
    }
    return null;
  }

  String? _validateLocationName(String? value, String fieldName) {
    final String text = value?.trim() ?? '';
    if (text.isEmpty) {
      return 'Please enter $fieldName.';
    }
    if (!RegExp(r"^[A-Za-z\s'-]+$").hasMatch(text)) {
      return '$fieldName can only contain letters.';
    }
    return null;
  }

  String? _validateContactName(String? value) {
    final String name = value?.trim() ?? '';

    if (name.isEmpty) {
      return 'Please enter contact person name.';
    }

    if (name.length < 2) {
      return 'Please enter a valid contact person name.';
    }

    if (!RegExp(r'^[A-Za-z ]+$').hasMatch(name)) {
      return 'Name can only contain letters and spaces.';
    }

    return null;
  }

  String? _validateEmail(String? value) {
    final String email = value?.trim() ?? '';
    if (email.isEmpty) {
      return 'Please enter contact email.';
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Please enter a valid email address.';
    }
    return null;
  }

  String? _validatePhone(String? value) {
    final String phone = value?.trim() ?? '';
    if (phone.isEmpty) {
      return 'Please enter contact number.';
    }
    if (!RegExp(r'^\d+$').hasMatch(phone)) {
      return 'Contact number can only contain numbers.';
    }
    if (phone.length < 9) {
      return 'Contact number must contain at least 9 digits.';
    }
    if (phone.length > 11) {
      return 'Contact number cannot exceed 11 digits.';
    }
    if (!phone.startsWith('01') && !phone.startsWith('04')) {
      return 'Contact number must start with 01 or 04.';
    }
    return null;
  }

  String? _validatePostcode(String? value) {
    final String postcode = value?.trim() ?? '';
    if (postcode.isEmpty) {
      return 'Please enter postcode.';
    }
    if (!RegExp(r'^\d+$').hasMatch(postcode)) {
      return 'Postcode can only contain numbers.';
    }
    if (postcode.length < 4) {
      return 'Please enter a valid postcode.';
    }
    if (postcode.length > 6) {
      return 'Postcode cannot exceed 6 digits.';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final String password = value ?? '';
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
    if (_isCommonPassword(password) || _hasSimpleSequence(password)) {
      return 'This password is too easy to guess.';
    }
    return null;
  }

  String? _validateConfirmPassword(String? value) {
    final String password = value ?? '';
    if (password.isEmpty) {
      return 'Please confirm your password.';
    }
    if (password != _passwordController.text) {
      return 'Passwords do not match.';
    }
    return null;
  }

  bool _isCommonPassword(String password) {
    const List<String> commonPasswords = <String>[
      'password',
      'password123',
      'password1234',
      '12345678',
      '123456789',
      '1234567890',
      'qwerty',
      'qwerty123',
      'abc123',
      'admin123',
      'letmein',
      'welcome',
      'iloveyou',
    ];
    return commonPasswords.contains(password.toLowerCase());
  }

  bool _hasSimpleSequence(String password) {
    const List<String> sequences = <String>[
      '123456',
      '654321',
      'abcdef',
      'fedcba',
      'qwerty',
      'asdfgh',
    ];
    final String value = password.toLowerCase();
    return sequences.any(value.contains);
  }

  void _updatePasswordStrength(String password) {
    String strength = '';
    if (password.isNotEmpty) {
      int score = 0;
      if (password.length >= 8) {
        score++;
      }
      if (password.length >= 12) {
        score++;
      }
      if (RegExp(r'[a-z]').hasMatch(password)) {
        score++;
      }
      if (RegExp(r'[A-Z]').hasMatch(password)) {
        score++;
      }
      if (RegExp(r'[0-9]').hasMatch(password)) {
        score++;
      }
      if (RegExp(r'[!@#$%^&*(),.?{}|<>_+=/-]').hasMatch(password)) {
        score++;
      }
      if (_isCommonPassword(password) || _hasSimpleSequence(password)) {
        score = 1;
      }
      strength = score <= 3 ? 'Weak' : (score <= 5 ? 'Medium' : 'Strong');
    }
    if (_passwordStrength != strength && mounted) {
      setState(() => _passwordStrength = strength);
    }
  }

  Widget _buildPasswordStrength() {
    if (_passwordController.text.isEmpty) {
      return const SizedBox.shrink();
    }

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

      case 'Weak':
      default:
        progress = 0.33;
        strengthColor = AppStyles.passwordWeak;
        break;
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

          final bool compactHeight = screenHeight < 850;

          final double horizontalPadding = (screenWidth * 0.06).clamp(
            20.0,

            30.0,
          );

          final double contentMaxWidth = screenWidth >= 600
              ? AppStyles.authMaxWidth
              : screenWidth;

          final double logoWidth = (screenWidth * 0.48).clamp(170.0, 215.0);

          final double bunnyWidth = (screenWidth * 0.25).clamp(82.0, 112.0);

          return Stack(
            fit: StackFit.expand,

            children: [
              // ==============================================================

              // BACKGROUND

              // ==============================================================
              Positioned.fill(
                child: Image.asset(
                  'assets/images/auth_background.png',

                  fit: BoxFit.cover,

                  alignment: Alignment.center,
                ),
              ),

              // ==============================================================

              // CONTENT

              // ==============================================================
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, safeConstraints) {
                    final double availableHeight = safeConstraints.maxHeight;

                    return SingleChildScrollView(
                      controller: _scrollController,

                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,

                      physics: const ClampingScrollPhysics(),

                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: availableHeight),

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
                                  top: compactHeight ? 16 : 22,

                                  bottom: 28,
                                ),

                                child: Column(
                                  mainAxisSize: MainAxisSize.min,

                                  crossAxisAlignment: CrossAxisAlignment.start,

                                  children: [
                                    // ========================================

                                    // LOGO

                                    // ========================================
                                    Center(
                                      child: Image.asset(
                                        'assets/images/momease_logo.png',

                                        width: logoWidth,

                                        fit: BoxFit.contain,
                                      ),
                                    ),

                                    SizedBox(height: compactHeight ? 5 : 9),

                                    // ========================================

                                    // HEADER

                                    // ========================================
                                    _buildHeader(bunnyWidth: bunnyWidth),

                                    const SizedBox(height: 12),

                                    // ========================================

                                    // STEP INDICATOR

                                    // ========================================
                                    _buildStepIndicator(),

                                    SizedBox(height: compactHeight ? 16 : 20),

                                    // ========================================

                                    // CURRENT STEP

                                    // ========================================
                                    AnimatedSwitcher(
                                      duration: const Duration(
                                        milliseconds: 220,
                                      ),

                                      child: _buildCurrentStep(
                                        compactHeight: compactHeight,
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
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ==========================================================================

  // HEADER

  // ==========================================================================

  Widget _buildHeader({required double bunnyWidth}) {
    return SizedBox(
      height: 108,

      child: Stack(
        clipBehavior: Clip.none,

        children: [
          Align(
            alignment: Alignment.centerLeft,

            child: Padding(
              padding: EdgeInsets.only(right: bunnyWidth * 0.80),

              child: Column(
                mainAxisSize: MainAxisSize.min,

                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,

                    alignment: Alignment.centerLeft,

                    child: RichText(
                      maxLines: 1,

                      text: TextSpan(
                        style: AppStyles.pageTitleNavy,

                        children: [
                          TextSpan(text: 'Create Recovery '),

                          TextSpan(
                            text: 'Centre',

                            style: TextStyle(color: AppStyles.pink),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 2),

                  const FittedBox(
                    fit: BoxFit.scaleDown,

                    alignment: Alignment.centerLeft,

                    child: Text(
                      'Account',

                      maxLines: 1,

                      style: AppStyles.pageTitleNavy,
                    ),
                  ),

                  const SizedBox(height: 8),

                  const FittedBox(
                    fit: BoxFit.scaleDown,

                    alignment: Alignment.centerLeft,

                    child: Text(
                      'Register your centre with MomEase ♥',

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
    );
  }

  // ==========================================================================

  // STEP INDICATOR

  // ==========================================================================

  Widget _buildStepIndicator() {
    const List<String> labels = ['Centre', 'Account', 'Review'];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        for (int i = 0; i < _totalSteps; i++) ...[
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    if (i > 0)
                      Expanded(
                        child: Container(
                          height: 2,

                          color: i <= _currentStep
                              ? AppStyles.pink
                              : AppStyles.softPurple,
                        ),
                      ),

                    _buildStepCircle(i),

                    if (i < _totalSteps - 1)
                      Expanded(
                        child: Container(
                          height: 2,

                          color: i < _currentStep
                              ? AppStyles.pink
                              : AppStyles.softPurple,
                        ),
                      ),
                  ],
                ),

                const SizedBox(height: 6),

                Text(
                  labels[i],

                  textAlign: TextAlign.center,

                  maxLines: 1,

                  style: i == _currentStep
                      ? AppStyles.stepLabelActive
                      : AppStyles.stepLabel,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStepCircle(int index) {
    final bool completed = index < _currentStep;

    final bool active = index == _currentStep;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),

      width: 29,

      height: 29,

      decoration: BoxDecoration(
        shape: BoxShape.circle,

        color: completed || active ? AppStyles.pink : Colors.white,

        border: Border.all(
          color: completed || active ? AppStyles.pink : AppStyles.softPurple,

          width: 1.3,
        ),

        boxShadow: active
            ? [
                BoxShadow(
                  color: AppStyles.pink.withValues(alpha: 0.15),

                  blurRadius: 7,
                ),
              ]
            : null,
      ),

      child: Center(
        child: completed
            ? const Icon(Icons.check_rounded, color: Colors.white, size: 17)
            : Text(
                '${index + 1}',

                style: active
                    ? AppStyles.stepNumberActive
                    : AppStyles.stepNumber,
              ),
      ),
    );
  }

  // ==========================================================================

  // CURRENT STEP

  // ==========================================================================

  Widget _buildCurrentStep({required bool compactHeight}) {
    switch (_currentStep) {
      case 0:
        return _buildCentreStep(
          key: const ValueKey('centre'),

          compactHeight: compactHeight,
        );

      case 1:
        return _buildAccountStep(
          key: const ValueKey('account'),

          compactHeight: compactHeight,
        );

      case 2:
        return _buildReviewStep(
          key: const ValueKey('review'),

          compactHeight: compactHeight,
        );

      default:
        return const SizedBox.shrink();
    }
  }

  // ==========================================================================

  // STEP 1 - CENTRE INFORMATION

  // ==========================================================================

  Widget _buildCentreStep({required Key key, required bool compactHeight}) {
    final double gap = compactHeight ? 11 : 14;

    return Form(
      key: _centreFormKey,

      child: Column(
        key: key,

        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          _buildSectionTitle(
            title: 'Centre Information',

            subtitle: 'Tell us about your recovery centre.',
          ),

          SizedBox(height: gap),

          _buildLabel('Centre Name'),

          const SizedBox(height: 6),

          _buildTextField(
            controller: _centreNameController,

            hintText: 'Enter centre name',

            icon: Icons.apartment_rounded,

            textInputAction: TextInputAction.next,

            validator: _validateCentreName,
          ),

          SizedBox(height: gap),

          AddressAutocompleteField(
            controller: _addressController,

            hintText: 'Search for centre address',

            validator: (value) =>
                _requiredValidator(value, 'your centre address'),

            onSelected: _handleAddressSelected,
          ),

          SizedBox(height: gap),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    _buildLabel('City'),

                    const SizedBox(height: 6),

                    _buildTextField(
                      controller: _cityController,

                      hintText: 'City',

                      icon: Icons.location_city_outlined,

                      textInputAction: TextInputAction.next,

                      validator: (value) =>
                          _validateLocationName(value, 'City'),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    _buildLabel('State'),

                    const SizedBox(height: 6),

                    _buildTextField(
                      controller: _stateController,

                      hintText: 'State',

                      icon: Icons.map_outlined,

                      textInputAction: TextInputAction.next,

                      validator: (value) =>
                          _validateLocationName(value, 'State'),
                    ),
                  ],
                ),
              ),
            ],
          ),

          SizedBox(height: gap),

          _buildLabel('Postcode'),

          const SizedBox(height: 6),

          _buildTextField(
            controller: _postcodeController,

            hintText: 'Enter postcode',

            icon: Icons.markunread_mailbox_outlined,

            keyboardType: TextInputType.number,

            textInputAction: TextInputAction.done,

            validator: _validatePostcode,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
          ),

          const SizedBox(height: 22),

          _buildPrimaryButton(text: 'Next', onPressed: _handleNext),

          const SizedBox(height: 6),

          _buildBackButton(),
        ],
      ),
    );
  }

  // ==========================================================================

  // STEP 2 - CONTACT & ACCOUNT

  // ==========================================================================

  Widget _buildAccountStep({required Key key, required bool compactHeight}) {
    final double gap = compactHeight ? 11 : 14;

    return Form(
      key: _accountFormKey,

      child: Column(
        key: key,

        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          _buildSectionTitle(
            title: 'Contact & Account',

            subtitle: 'Set up your centre contact and login details.',
          ),

          SizedBox(height: gap),

          _buildLabel('Contact Person'),

          const SizedBox(height: 6),

          _buildTextField(
            controller: _contactNameController,
            hintText: 'Enter contact person name',
            icon: Icons.person_outline_rounded,
            keyboardType: TextInputType.name,
            textInputAction: TextInputAction.next,
            validator: _validateContactName,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z ]')),
            ],
          ),

          SizedBox(height: gap),

          _buildLabel('Contact Email'),

          const SizedBox(height: 6),

          _buildTextField(
            controller: _emailController,

            hintText: 'Enter contact email',

            icon: Icons.mail_outline_rounded,

            keyboardType: TextInputType.emailAddress,

            textInputAction: TextInputAction.next,

            validator: _validateEmail,
          ),

          SizedBox(height: gap),

          _buildLabel('Contact Number'),

          const SizedBox(height: 6),

          _buildTextField(
            controller: _phoneController,

            hintText: 'Enter contact number',

            icon: Icons.phone_outlined,

            keyboardType: TextInputType.phone,

            textInputAction: TextInputAction.next,

            validator: _validatePhone,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(11),
            ],
          ),

          SizedBox(height: gap),

          _buildLabel('Password'),

          const SizedBox(height: 6),

          _buildTextField(
            controller: _passwordController,

            hintText: 'Create a password',

            icon: Icons.lock_outline_rounded,

            obscureText: _obscurePassword,

            textInputAction: TextInputAction.next,

            validator: _validatePassword,
            onChanged: _updatePasswordStrength,

            suffixIcon: IconButton(
              tooltip: _obscurePassword ? 'Show password' : 'Hide password',

              onPressed: () {
                setState(() {
                  _obscurePassword = !_obscurePassword;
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

          SizedBox(height: gap),

          _buildLabel('Confirm Password'),

          const SizedBox(height: 6),

          _buildTextField(
            controller: _confirmPasswordController,

            hintText: 'Confirm your password',

            icon: Icons.lock_outline_rounded,

            obscureText: _obscureConfirmPassword,

            textInputAction: TextInputAction.done,

            validator: _validateConfirmPassword,

            onFieldSubmitted: (_) {
              _handleNext();
            },

            suffixIcon: IconButton(
              tooltip: _obscureConfirmPassword
                  ? 'Show password'
                  : 'Hide password',

              onPressed: () {
                setState(() {
                  _obscureConfirmPassword = !_obscureConfirmPassword;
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

          const SizedBox(height: 22),

          _buildPrimaryButton(text: 'Review', onPressed: _handleNext),

          const SizedBox(height: 6),

          _buildBackButton(),
        ],
      ),
    );
  }

  // ==========================================================================

  // STEP 3 - REVIEW

  // ==========================================================================

  Widget _buildReviewStep({required Key key, required bool compactHeight}) {
    return Column(
      key: key,

      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        _buildSectionTitle(
          title: 'Review & Create',

          subtitle: 'Check your information before creating your account.',
        ),

        SizedBox(height: compactHeight ? 14 : 18),

        // ====================================================================

        // CENTRE REVIEW

        // ====================================================================
        _buildReviewCard(
          title: 'Centre Information',

          icon: Icons.apartment_rounded,

          onEdit: () => _goToStep(0),

          children: [
            _buildReviewItem('Centre Name', _centreNameController.text.trim()),

            _buildReviewItem('Address', _addressController.text.trim()),

            _buildReviewItem('Location', _buildLocationText()),
          ],
        ),

        const SizedBox(height: 13),

        // ====================================================================

        // ACCOUNT REVIEW

        // ====================================================================
        _buildReviewCard(
          title: 'Contact & Account',

          icon: Icons.person_outline_rounded,

          onEdit: () => _goToStep(1),

          children: [
            _buildReviewItem(
              'Contact Person',

              _contactNameController.text.trim(),
            ),

            _buildReviewItem('Email', _emailController.text.trim()),

            _buildReviewItem('Contact Number', _phoneController.text.trim()),

            _buildReviewItem('Password', '••••••••'),
          ],
        ),

        const SizedBox(height: 14),

        // ====================================================================

        // TERMS

        // ====================================================================
        _buildTermsRow(),

        const SizedBox(height: 18),

        // ====================================================================

        // CREATE ACCOUNT

        // ====================================================================
        _buildPrimaryButton(
          text: 'Create Account',

          onPressed: _isLoading ? null : _handleCreateAccount,

          loading: _isLoading,
        ),

        const SizedBox(height: 6),

        _buildBackButton(),

        const SizedBox(height: 12),

        _buildLoginRow(),

        const SizedBox(height: 12),
      ],
    );
  }

  // ==========================================================================

  // SECTION TITLE

  // ==========================================================================

  Widget _buildSectionTitle({required String title, required String subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Text(title, style: AppStyles.sectionTitle),

        const SizedBox(height: 4),

        Text(subtitle, style: AppStyles.sectionSubtitle),
      ],
    );
  }

  // ==========================================================================

  // LABEL

  // ==========================================================================

  Widget _buildLabel(String text) {
    return Text(text, style: AppStyles.inputLabel);
  }

  // ==========================================================================

  // TEXT FIELD

  // ==========================================================================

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
      validator: validator,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      obscureText: obscureText,
      onFieldSubmitted: onFieldSubmitted,
      onChanged: onChanged,
      inputFormatters: inputFormatters,
      autocorrect: false,
      enableSuggestions: !obscureText,
      style: AppStyles.inputText,
      decoration: AppStyles.inputDecoration(
        hintText: hintText,
        prefixIcon: icon,
        suffixIcon: suffixIcon,
      ),
    );
  }

  // REVIEW CARD

  // ==========================================================================

  Widget _buildReviewCard({
    required String title,

    required IconData icon,

    required VoidCallback onEdit,

    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(15),

      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.72),

        borderRadius: BorderRadius.circular(AppStyles.cardRadius),

        border: Border.all(
          color: AppStyles.fieldBorder.withValues(alpha: 0.85),
        ),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              Container(
                width: 34,

                height: 34,

                decoration: BoxDecoration(
                  color: AppStyles.softPinkBackground,

                  borderRadius: BorderRadius.circular(10),
                ),

                child: Icon(icon, color: AppStyles.pink, size: 19),
              ),

              const SizedBox(width: 10),

              Expanded(child: Text(title, style: AppStyles.reviewCardTitle)),

              TextButton(
                onPressed: onEdit,

                style: AppStyles.textButtonStyle(),

                child: const Text('Edit', style: AppStyles.textButton),
              ),
            ],
          ),

          const SizedBox(height: 11),

          ...children,
        ],
      ),
    );
  }

  Widget _buildReviewItem(String label, String value) {
    final String displayValue = value.trim().isEmpty ? '-' : value.trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 9),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          SizedBox(
            width: 105,

            child: Text(label, style: AppStyles.reviewLabel),
          ),

          const SizedBox(width: 7),

          Expanded(child: Text(displayValue, style: AppStyles.reviewValue)),
        ],
      ),
    );
  }

  String _buildLocationText() {
    final List<String> parts = [
      _cityController.text.trim(),

      _stateController.text.trim(),

      _postcodeController.text.trim(),
    ].where((value) => value.isNotEmpty).toList();

    if (parts.isEmpty) {
      return '-';
    }

    return parts.join(', ');
  }

  // ==========================================================================

  // TERMS

  // ==========================================================================

  Widget _buildTermsRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,

      children: [
        SizedBox(
          width: 26,

          height: 26,

          child: Checkbox(
            value: _acceptedTerms,

            onChanged: (value) {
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

            children: [
              Text('I agree to the', style: AppStyles.termsText),

              Text('Terms & Privacy Policy', style: AppStyles.termsAction),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================================================

  // PRIMARY BUTTON

  // ==========================================================================

  Widget _buildPrimaryButton({
    required String text,

    required VoidCallback? onPressed,

    bool loading = false,
  }) {
    return SizedBox(
      width: double.infinity,

      height: AppStyles.primaryButtonHeight,

      child: DecoratedBox(
        decoration: AppStyles.primaryButtonDecoration(),

        child: ElevatedButton(
          onPressed: onPressed,

          style: AppStyles.primaryButtonStyle(),

          child: loading
              ? const SizedBox(
                  width: 20,

                  height: 20,

                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,

                    color: Colors.white,
                  ),
                )
              : Text(text, style: AppStyles.primaryButtonText),
        ),
      ),
    );
  }

  // ==========================================================================

  // BACK BUTTON

  // ==========================================================================

  Widget _buildBackButton() {
    return Center(
      child: TextButton(
        onPressed: _isLoading ? null : _handleBack,

        style: AppStyles.textButtonStyle(),

        child: Text(
          _currentStep == 0 ? 'Back' : 'Previous',

          style: AppStyles.textButton,
        ),
      ),
    );
  }

  // ==========================================================================

  // LOGIN ROW

  // ==========================================================================

  Widget _buildLoginRow() {
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,

        crossAxisAlignment: WrapCrossAlignment.center,

        spacing: 4,

        children: [
          const Text('Already have an account?', style: AppStyles.bottomText),

          InkWell(
            onTap: () {
              Navigator.of(context).popUntil((route) => route.isFirst);
            },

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
}
