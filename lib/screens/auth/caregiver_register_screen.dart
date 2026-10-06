import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../utils/app_styles.dart';

class CaregiverRegisterScreen extends StatefulWidget {
  const CaregiverRegisterScreen({super.key});

  @override
  State<CaregiverRegisterScreen> createState() =>
      _CaregiverRegisterScreenState();
}

class _CaregiverRegisterScreenState
    extends State<CaregiverRegisterScreen> {
  // ==========================================================================
  // FORM
  // ==========================================================================

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _fullNameController =
      TextEditingController();

  final TextEditingController _emailController =
      TextEditingController();

  final TextEditingController _phoneController =
      TextEditingController();

  final TextEditingController _linkCodeController =
      TextEditingController();

  final TextEditingController _passwordController =
      TextEditingController();

  final TextEditingController _confirmPasswordController =
      TextEditingController();

  // ==========================================================================
  // STATE
  // ==========================================================================

  String? _selectedRelationship = 'husband';

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _acceptedTerms = false;
  bool _isLoading = false;

  // ==========================================================================
  // DISPOSE
  // ==========================================================================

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

  // ==========================================================================
  // CREATE ACCOUNT
  // ==========================================================================

  Future<void> _handleCreateAccount() async {
    FocusScope.of(context).unfocus();

    final bool formValid =
        _formKey.currentState?.validate() ?? false;

    if (!formValid || _isLoading) {
      return;
    }

    if (_selectedRelationship == null) {
      _showMessage(
        'Please select your relationship.',
      );
      return;
    }

    if (!_acceptedTerms) {
      _showMessage(
        'Please agree to the Terms & Privacy Policy.',
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // ======================================================================
      // SUPABASE REGISTRATION
      // ======================================================================
      //
      // This screen only handles UI and form validation for now.
      //
      // The real registration flow will later be:
      //
      // CaregiverRegisterScreen
      //          ↓
      // AuthController
      //          ↓
      // AuthService
      //          ↓
      // Supabase Auth + Database
      //
      // Registration data:
      //
      // Full Name:
      // _fullNameController.text.trim()
      //
      // Email:
      // _emailController.text.trim()
      //
      // Phone:
      // _phoneController.text.trim()
      //
      // Relationship:
      // _selectedRelationship
      //
      // Caregiver Linking Code:
      // _linkCodeController.text.trim()
      //
      // Password:
      // _passwordController.text
      //
      // Role:
      // caregiver
      //
      // IMPORTANT:
      // Password belongs to Supabase Auth only.
      // It must NOT be stored in public.user_accounts.
      //
      // The caregiver linking code will later be validated against
      // PregnancyProfile.caregiverLinkingCode before creating
      // the CaregiverLink record.
      // ======================================================================

      await Future<void>.delayed(
        const Duration(milliseconds: 300),
      );

      if (!mounted) {
        return;
      }

      _showMessage(
        'Caregiver registration will be connected to Supabase next.',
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
  // GOOGLE
  // ==========================================================================

  void _handleGoogle() {
    FocusScope.of(context).unfocus();

    _showMessage(
      'Google registration will be connected later.',
    );
  }

  // ==========================================================================
  // BACK TO LOGIN
  // ==========================================================================

  void _backToLogin() {
    FocusScope.of(context).unfocus();

    Navigator.of(context).popUntil(
      (route) => route.isFirst,
    );
  }

  // ==========================================================================
  // MESSAGE
  // ==========================================================================

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // ==========================================================================
  // VALIDATION
  // ==========================================================================

  String? _validateFullName(String? value) {
    final String text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'Please enter your full name.';
    }

    if (text.length < 2) {
      return 'Please enter a valid full name.';
    }

    return null;
  }

  String? _validateEmail(String? value) {
    final String email = value?.trim() ?? '';

    if (email.isEmpty) {
      return 'Please enter your email address.';
    }

    final bool valid = RegExp(
      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
    ).hasMatch(email);

    if (!valid) {
      return 'Please enter a valid email address.';
    }

    return null;
  }

  String? _validatePhone(String? value) {
    final String phone = value?.trim() ?? '';

    if (phone.isEmpty) {
      return 'Please enter your phone number.';
    }

    final String numbersOnly =
        phone.replaceAll(
      RegExp(r'[^0-9]'),
      '',
    );

    if (numbersOnly.length < 8) {
      return 'Please enter a valid phone number.';
    }

    return null;
  }

  String? _validateLinkCode(String? value) {
    final String code = value?.trim() ?? '';

    if (code.isEmpty) {
      return 'Please enter the caregiver link code.';
    }

    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      return 'Link code must contain 6 digits.';
    }

    return null;
  }

  String? _validatePassword(String? value) {
    final String password = value ?? '';

    if (password.isEmpty) {
      return 'Please enter your password.';
    }

    if (password.length < 6) {
      return 'Password must be at least 6 characters.';
    }

    return null;
  }

  String? _validateConfirmPassword(String? value) {
    final String confirmPassword = value ?? '';

    if (confirmPassword.isEmpty) {
      return 'Please confirm your password.';
    }

    if (confirmPassword != _passwordController.text) {
      return 'Passwords do not match.';
    }

    return null;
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
          final double screenWidth =
              constraints.maxWidth;

          final double screenHeight =
              constraints.maxHeight;

          final bool compactHeight =
              screenHeight < 850;

          final bool veryCompactHeight =
              screenHeight < 700;

          final bool narrowScreen =
              screenWidth < 360;

          // ==================================================================
          // RESPONSIVE WIDTH
          // ==================================================================

          final double horizontalPadding =
              (screenWidth * 0.065).clamp(
            20.0,
            30.0,
          );

          final double contentMaxWidth =
              screenWidth >= 600
                  ? AppStyles.authMaxWidth
                  : screenWidth;

          // ==================================================================
          // LOGO
          // ==================================================================

          final double logoWidth =
              (screenWidth * 0.50).clamp(
            175.0,
            225.0,
          );

          // ==================================================================
          // BUNNY
          // ==================================================================

          final double bunnyWidth =
              (screenWidth * 0.34).clamp(
            112.0,
            150.0,
          );

          // ==================================================================
          // RESPONSIVE HEIGHT / SPACING
          // ==================================================================

          final double topSpacing =
              veryCompactHeight
                  ? 14.0
                  : compactHeight
                      ? 18.0
                      : 24.0;

          final double logoBottomSpacing =
              veryCompactHeight
                  ? 4.0
                  : compactHeight
                      ? 7.0
                      : 10.0;

          final double headerHeight =
              veryCompactHeight
                  ? 118.0
                  : compactHeight
                      ? 128.0
                      : 140.0;

          final double fieldGap =
              veryCompactHeight
                  ? 7.0
                  : compactHeight
                      ? 9.0
                      : 11.0;

          return Stack(
            fit: StackFit.expand,
            children: [
              // ==============================================================
              // AUTH BACKGROUND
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
                  builder: (
                    context,
                    safeConstraints,
                  ) {
                    final double availableHeight =
                        safeConstraints.maxHeight;

                    return SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior
                              .onDrag,
                      physics:
                          const ClampingScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: availableHeight,
                        ),
                        child: Padding(
                          padding:
                              EdgeInsets.symmetric(
                            horizontal:
                                horizontalPadding,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints:
                                  BoxConstraints(
                                maxWidth:
                                    contentMaxWidth,
                              ),
                              child: Padding(
                                padding:
                                    EdgeInsets.only(
                                  top: topSpacing,
                                  bottom: 26.0,
                                ),
                                child: Form(
                                  key: _formKey,
                                  child: Column(
                                    mainAxisSize:
                                        MainAxisSize
                                            .min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment
                                            .start,
                                    children: [
                                      // ======================================
                                      // LOGO
                                      // ======================================

                                      Center(
                                        child:
                                            Image.asset(
                                          'assets/images/momease_logo.png',
                                          width:
                                              logoWidth,
                                          fit: BoxFit
                                              .contain,
                                        ),
                                      ),

                                      SizedBox(
                                        height:
                                            logoBottomSpacing,
                                      ),

                                      // ======================================
                                      // HEADER
                                      // ======================================

                                      _buildHeader(
                                        bunnyWidth:
                                            bunnyWidth,
                                        headerHeight:
                                            headerHeight,
                                      ),

                                      SizedBox(
                                        height:
                                            veryCompactHeight
                                                ? 5
                                                : 8,
                                      ),

                                      // ======================================
                                      // FULL NAME
                                      // ======================================

                                      _buildLabel(
                                        'Full Name',
                                      ),

                                      const SizedBox(
                                        height: 5,
                                      ),

                                      _buildTextField(
                                        controller:
                                            _fullNameController,
                                        hintText:
                                            'Enter your full name',
                                        icon: Icons
                                            .person_outline_rounded,
                                        keyboardType:
                                            TextInputType
                                                .name,
                                        textInputAction:
                                            TextInputAction
                                                .next,
                                        validator:
                                            _validateFullName,
                                      ),

                                      SizedBox(
                                        height:
                                            fieldGap,
                                      ),

                                      // ======================================
                                      // EMAIL
                                      // ======================================

                                      _buildLabel(
                                        'Email Address',
                                      ),

                                      const SizedBox(
                                        height: 5,
                                      ),

                                      _buildTextField(
                                        controller:
                                            _emailController,
                                        hintText:
                                            'Enter your email address',
                                        icon: Icons
                                            .mail_outline_rounded,
                                        keyboardType:
                                            TextInputType
                                                .emailAddress,
                                        textInputAction:
                                            TextInputAction
                                                .next,
                                        validator:
                                            _validateEmail,
                                      ),

                                      SizedBox(
                                        height:
                                            fieldGap,
                                      ),

                                      // ======================================
                                      // PHONE
                                      // ======================================

                                      _buildLabel(
                                        'Phone Number',
                                      ),

                                      const SizedBox(
                                        height: 5,
                                      ),

                                      _buildTextField(
                                        controller:
                                            _phoneController,
                                        hintText:
                                            'Enter your phone number',
                                        icon: Icons
                                            .phone_outlined,
                                        keyboardType:
                                            TextInputType
                                                .phone,
                                        textInputAction:
                                            TextInputAction
                                                .next,
                                        validator:
                                            _validatePhone,
                                      ),

                                      SizedBox(
                                        height:
                                            fieldGap,
                                      ),

                                      // ======================================
                                      // RELATIONSHIP
                                      // ======================================

                                      _buildLabel(
                                        'Relationship',
                                      ),

                                      const SizedBox(
                                        height: 6,
                                      ),

                                      _buildRelationshipSelector(
                                        narrowScreen:
                                            narrowScreen,
                                      ),

                                      SizedBox(
                                        height:
                                            fieldGap,
                                      ),

                                      // ======================================
                                      // CAREGIVER LINK CODE
                                      // ======================================

                                      _buildLabel(
                                        'Caregiver Link Code',
                                      ),

                                      const SizedBox(
                                        height: 5,
                                      ),

                                      _buildLinkCodeField(),

                                      SizedBox(
                                        height:
                                            fieldGap,
                                      ),

                                      // ======================================
                                      // PASSWORD
                                      // ======================================

                                      _buildLabel(
                                        'Password',
                                      ),

                                      const SizedBox(
                                        height: 5,
                                      ),

                                      _buildTextField(
                                        controller:
                                            _passwordController,
                                        hintText:
                                            'Create a password',
                                        icon: Icons
                                            .lock_outline_rounded,
                                        obscureText:
                                            _obscurePassword,
                                        textInputAction:
                                            TextInputAction
                                                .next,
                                        validator:
                                            _validatePassword,
                                        suffixIcon:
                                            IconButton(
                                          tooltip:
                                              _obscurePassword
                                                  ? 'Show password'
                                                  : 'Hide password',
                                          onPressed:
                                              () {
                                            setState(
                                              () {
                                                _obscurePassword =
                                                    !_obscurePassword;
                                              },
                                            );
                                          },
                                          icon: Icon(
                                            _obscurePassword
                                                ? Icons
                                                    .visibility_off_outlined
                                                : Icons
                                                    .visibility_outlined,
                                            color:
                                                AppStyles
                                                    .purple,
                                            size:
                                                AppStyles
                                                    .inputIconSize,
                                          ),
                                        ),
                                      ),

                                      SizedBox(
                                        height:
                                            fieldGap,
                                      ),

                                      // ======================================
                                      // CONFIRM PASSWORD
                                      // ======================================

                                      _buildLabel(
                                        'Confirm Password',
                                      ),

                                      const SizedBox(
                                        height: 5,
                                      ),

                                      _buildTextField(
                                        controller:
                                            _confirmPasswordController,
                                        hintText:
                                            'Confirm your password',
                                        icon: Icons
                                            .lock_outline_rounded,
                                        obscureText:
                                            _obscureConfirmPassword,
                                        textInputAction:
                                            TextInputAction
                                                .done,
                                        validator:
                                            _validateConfirmPassword,
                                        onFieldSubmitted:
                                            (_) {
                                          if (!_isLoading) {
                                            _handleCreateAccount();
                                          }
                                        },
                                        suffixIcon:
                                            IconButton(
                                          tooltip:
                                              _obscureConfirmPassword
                                                  ? 'Show password'
                                                  : 'Hide password',
                                          onPressed:
                                              () {
                                            setState(
                                              () {
                                                _obscureConfirmPassword =
                                                    !_obscureConfirmPassword;
                                              },
                                            );
                                          },
                                          icon: Icon(
                                            _obscureConfirmPassword
                                                ? Icons
                                                    .visibility_off_outlined
                                                : Icons
                                                    .visibility_outlined,
                                            color:
                                                AppStyles
                                                    .purple,
                                            size:
                                                AppStyles
                                                    .inputIconSize,
                                          ),
                                        ),
                                      ),

                                      SizedBox(
                                        height:
                                            compactHeight
                                                ? 7
                                                : 9,
                                      ),

                                      // ======================================
                                      // TERMS
                                      // ======================================

                                      _buildTermsRow(),

                                      SizedBox(
                                        height:
                                            compactHeight
                                                ? 9
                                                : 12,
                                      ),

                                      // ======================================
                                      // CREATE ACCOUNT
                                      // ======================================

                                      Padding(
                                        padding:
                                            EdgeInsets
                                                .symmetric(
                                          horizontal:
                                              (screenWidth *
                                                      0.02)
                                                  .clamp(
                                            0.0,
                                            8.0,
                                          ),
                                        ),
                                        child:
                                            _buildCreateAccountButton(),
                                      ),

                                      SizedBox(
                                        height:
                                            compactHeight
                                                ? 8
                                                : 11,
                                      ),

                                      // ======================================
                                      // OR
                                      // ======================================

                                      _buildOrDivider(),

                                      SizedBox(
                                        height:
                                            compactHeight
                                                ? 8
                                                : 10,
                                      ),

                                      // ======================================
                                      // GOOGLE
                                      // ======================================

                                      Padding(
                                        padding:
                                            EdgeInsets
                                                .symmetric(
                                          horizontal:
                                              (screenWidth *
                                                      0.02)
                                                  .clamp(
                                            0.0,
                                            8.0,
                                          ),
                                        ),
                                        child:
                                            _buildGoogleButton(),
                                      ),

                                      SizedBox(
                                        height:
                                            compactHeight
                                                ? 8
                                                : 10,
                                      ),

                                      // ======================================
                                      // LOGIN
                                      // ======================================

                                      _buildLoginRow(),

                                      const SizedBox(
                                        height: 20,
                                      ),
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

  // ==========================================================================
  // HEADER
  // ==========================================================================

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
              padding: EdgeInsets.only(
                right: bunnyWidth * 0.68,
              ),
              child: Column(
                mainAxisSize:
                    MainAxisSize.min,
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment:
                        Alignment.centerLeft,
                    child: Text(
                      'Create Caregiver',
                      maxLines: 1,
                      style:
                          AppStyles.pageTitleNavy,
                    ),
                  ),

                  const Text(
                    'Account',
                    style:
                        AppStyles.pageTitlePink,
                  ),

                  const SizedBox(
                    height: 8,
                  ),

                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment:
                        Alignment.centerLeft,
                    child: Text(
                      'Join MomEase to support your loved one ♥',
                      maxLines: 1,
                      style:
                          AppStyles.pageSubtitle,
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
  // LABEL
  // ==========================================================================

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: AppStyles.inputLabel,
    );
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
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      obscureText: obscureText,
      validator: validator,
      onFieldSubmitted: onFieldSubmitted,
      autocorrect: false,
      style: AppStyles.inputText,
      decoration:
          AppStyles.inputDecoration(
        hintText: hintText,
        prefixIcon: icon,
        suffixIcon: suffixIcon,
      ),
    );
  }

  // ==========================================================================
  // RELATIONSHIP SELECTOR
  // ==========================================================================

  Widget _buildRelationshipSelector({
    required bool narrowScreen,
  }) {
    if (narrowScreen) {
      return Column(
        children: [
          _buildRelationshipButton(
            value: 'husband',
            text: 'Husband',
            icon:
                Icons.favorite_border_rounded,
          ),
          const SizedBox(
            height: 8,
          ),
          _buildRelationshipButton(
            value: 'family_member',
            text: 'Family Member',
            icon:
                Icons.people_outline_rounded,
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child:
              _buildRelationshipButton(
            value: 'husband',
            text: 'Husband',
            icon:
                Icons.favorite_border_rounded,
          ),
        ),
        const SizedBox(
          width: 8,
        ),
        Expanded(
          child:
              _buildRelationshipButton(
            value: 'family_member',
            text: 'Family Member',
            icon:
                Icons.people_outline_rounded,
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
    final bool selected =
        _selectedRelationship == value;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedRelationship =
                value;
          });
        },
        borderRadius:
            BorderRadius.circular(10),
        child: AnimatedContainer(
          duration:
              const Duration(
            milliseconds: 170,
          ),
          width: double.infinity,
          height: 42,
          padding:
              const EdgeInsets.symmetric(
            horizontal: 8,
          ),
          decoration: BoxDecoration(
            color: selected
                ? AppStyles
                    .softPinkBackground
                : Colors.white.withValues(
                    alpha: 0.70,
                  ),
            borderRadius:
                BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? const Color(
                      0xFFFFA7C9,
                    )
                  : const Color(
                      0xFFD9CCF6,
                    ),
              width:
                  selected ? 1.2 : 1.0,
            ),
          ),
          child: Row(
            mainAxisAlignment:
                MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected
                    ? AppStyles.pink
                    : AppStyles.purple,
              ),

              const SizedBox(
                width: 7,
              ),

              Flexible(
                child: FittedBox(
                  fit:
                      BoxFit.scaleDown,
                  child: Text(
                    text,
                    maxLines: 1,
                    style:
                        AppStyles.textButton
                            .copyWith(
                      color: selected
                          ? AppStyles.pink
                          : AppStyles
                              .purple,
                      fontWeight:
                          selected
                              ? FontWeight
                                  .w600
                              : FontWeight
                                  .w500,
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

  // ==========================================================================
  // CAREGIVER LINK CODE
  // ==========================================================================

  Widget _buildLinkCodeField() {
    return TextFormField(
      controller:
          _linkCodeController,
      keyboardType:
          TextInputType.number,
      textInputAction:
          TextInputAction.next,
      maxLength: 6,
      inputFormatters: [
        FilteringTextInputFormatter
            .digitsOnly,
        LengthLimitingTextInputFormatter(
          6,
        ),
      ],
      validator:
          _validateLinkCode,
      autocorrect: false,
      style:
          AppStyles.inputText.copyWith(
        letterSpacing: 1.0,
      ),
      decoration:
          AppStyles.inputDecoration(
        hintText:
            'Enter 6-digit link code',
        prefixIcon:
            Icons.link_rounded,
      ).copyWith(
        counterText: '',
        helperText:
            'Use the code provided by the pregnant woman',
        helperStyle:
            AppStyles.helperText,
        helperMaxLines: 1,
      ),
    );
  }

  // ==========================================================================
  // TERMS
  // ==========================================================================

  Widget _buildTermsRow() {
    return Row(
      crossAxisAlignment:
          CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 25,
          height: 25,
          child: Checkbox(
            value: _acceptedTerms,
            onChanged: (value) {
              setState(() {
                _acceptedTerms =
                    value ?? false;
              });
            },
            activeColor:
                AppStyles.pink,
            checkColor:
                Colors.white,
            side: const BorderSide(
              color:
                  Color(0xFFFF9BC4),
              width: 1.2,
            ),
            shape:
                RoundedRectangleBorder(
              borderRadius:
                  BorderRadius.circular(
                3,
              ),
            ),
            materialTapTargetSize:
                MaterialTapTargetSize
                    .shrinkWrap,
          ),
        ),

        const SizedBox(
          width: 7,
        ),

        const Expanded(
          child: Wrap(
            crossAxisAlignment:
                WrapCrossAlignment.center,
            spacing: 3,
            runSpacing: 2,
            children: [
              Text(
                'I agree to the',
                style:
                    AppStyles.termsText,
              ),
              Text(
                'Terms & Privacy Policy',
                style:
                    AppStyles.termsAction,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================================================
  // CREATE ACCOUNT BUTTON
  // ==========================================================================

 Widget _buildCreateAccountButton() {
  return SizedBox(
    width: double.infinity,
    height: AppStyles.primaryButtonHeight,
    child: DecoratedBox(
      decoration: AppStyles.primaryButtonDecoration(),
      child: ElevatedButton(
        onPressed: _isLoading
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
            : const Text(
                'Create Account',
                style: AppStyles.primaryButtonText,
              ),
      ),
    ),
  );
}

  // ==========================================================================
  // OR DIVIDER
  // ==========================================================================

  Widget _buildOrDivider() {
    return const Row(
      children: [
        Expanded(
          child: Divider(
            color:
                AppStyles.divider,
            thickness: 1,
          ),
        ),

        Padding(
          padding:
              EdgeInsets.symmetric(
            horizontal: 17,
          ),
          child: Text(
            'or',
            style: TextStyle(
              color:
                  AppStyles.purple,
              fontSize: 12,
              fontWeight:
                  FontWeight.w600,
            ),
          ),
        ),

        Expanded(
          child: Divider(
            color:
                AppStyles.divider,
            thickness: 1,
          ),
        ),
      ],
    );
  }

  // ==========================================================================
  // GOOGLE BUTTON
  // ==========================================================================

  Widget _buildGoogleButton() {
    return SizedBox(
      width: double.infinity,
      height:
          AppStyles.secondaryButtonHeight,
      child: OutlinedButton(
        onPressed: _handleGoogle,
        style:
            AppStyles
                .secondaryButtonStyle(),
        child: Row(
          mainAxisSize:
              MainAxisSize.min,
          mainAxisAlignment:
              MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/images/google_icon.png',
              width:
                  AppStyles.googleIconSize,
              height:
                  AppStyles.googleIconSize,
              fit: BoxFit.contain,
            ),

            const SizedBox(
              width: 13,
            ),

            const Flexible(
              child: Text(
                'Continue with Google',
                maxLines: 1,
                overflow:
                    TextOverflow.ellipsis,
                style: AppStyles
                    .secondaryButtonText,
              ),
            ),
          ],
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
        alignment:
            WrapAlignment.center,
        crossAxisAlignment:
            WrapCrossAlignment.center,
        spacing: 4,
        children: [
          const Text(
            'Already have an account?',
            style:
                AppStyles.bottomText,
          ),

          InkWell(
            onTap: _backToLogin,
            borderRadius:
                BorderRadius.circular(8),
            child: const Padding(
              padding:
                  EdgeInsets.symmetric(
                horizontal: 2,
                vertical: 5,
              ),
              child: Text(
                'Log In',
                style: AppStyles
                    .bottomAction,
              ),
            ),
          ),
        ],
      ),
    );
  }
}