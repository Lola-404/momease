import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/address_suggestion.dart';
import '../../utils/app_styles.dart';
import '../../widgets/address_autocomplete_field.dart';
import '../terms_privacy_screen.dart';
import '../../services/partnership_service.dart';

class ProviderRegisterScreen extends StatefulWidget {
  const ProviderRegisterScreen({super.key});

  @override
  State<ProviderRegisterScreen> createState() =>
      _ProviderRegisterScreenState();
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
  final GlobalKey<FormState> _contactFormKey = GlobalKey<FormState>();

  // ==========================================================================
  // CENTRE INFORMATION CONTROLLERS
  // ==========================================================================

  final TextEditingController _centreNameController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _cityController = TextEditingController();
  final TextEditingController _stateController = TextEditingController();
  final TextEditingController _postcodeController = TextEditingController();

  // ==========================================================================
  // CONTACT INFORMATION CONTROLLERS
  // ==========================================================================

  final TextEditingController _contactNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  // ==========================================================================
  // STATE
  // ==========================================================================

  bool _acceptedTerms = false;
  bool _isLoading = false;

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

    _scrollController.dispose();

    super.dispose();
  }

  // ==========================================================================
  // NEXT
  // ==========================================================================

  void _handleNext() {
    FocusScope.of(context).unfocus();

    if (_currentStep == 0) {
      final bool valid =
          _centreFormKey.currentState?.validate() ?? false;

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
      final bool valid =
          _contactFormKey.currentState?.validate() ?? false;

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
  // BUILD COMPLETE ADDRESS
  // ==========================================================================

  String _buildCompleteAddress() {
    final List<String> parts = <String>[
      _addressController.text.trim(),
      _cityController.text.trim(),
      _stateController.text.trim(),
      _postcodeController.text.trim(),
    ].where((String value) => value.isNotEmpty).toList();

    return parts.join(', ');
  }

  // ==========================================================================
  // SUBMIT PARTNERSHIP APPLICATION
  // ==========================================================================

  Future<void> _handleSubmitApplication() async {
    FocusScope.of(context).unfocus();

    if (_isLoading) {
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
      // PARTNERSHIP APPLICATION FLOW
      //
      // ProviderRegisterScreen
      //          ↓
      // PartnershipService
      //          ↓
      // Supabase RPC
      // submit_partnership_application()
      //          ↓
      // partnership_applications
      // status = pending
      //
      // IMPORTANT:
      //
      // No Supabase Auth account is created at this stage.
      // No password is collected or stored at this stage.
      //
      // The application stores:
      //
      // centre_name
      // centre_address
      // contact_person
      // contact_email
      // contact_number
      // status = pending
      //
      // After Clinic Admin approval:
      //
      // 1. A confinement_provider account will be created.
      // 2. The provider will receive an email.
      // 3. The provider will set their password for the first time.
      // 4. The provider can then log in to MomEase.
      //
      // Passwords must only be handled by Supabase Auth.
      // ======================================================================

      final String centreName = _centreNameController.text.trim();
      final String centreAddress = _buildCompleteAddress();
      final String contactPerson = _contactNameController.text.trim();
      final String contactEmail = _emailController.text.trim();
      final String contactNumber = _phoneController.text.trim();

      debugPrint(
        '[ProviderRegisterScreen] Partnership application prepared.',
      );
      debugPrint(
        '[ProviderRegisterScreen] Centre: $centreName',
      );
      debugPrint(
        '[ProviderRegisterScreen] Contact email: $contactEmail',
      );

      // TODO:
      // Connect these values to PartnershipService in the next step.
      //
      // await PartnershipService().submitApplication(
      //   centreName: centreName,
      //   centreAddress: centreAddress,
      //   contactPerson: contactPerson,
      //   contactEmail: contactEmail,
      //   contactNumber: contactNumber,
      // );

      await Future<void>.delayed(
        const Duration(milliseconds: 350),
      );

      if (!mounted) {
        return;
      }

      _showMessage(
        'Partnership application is ready to be connected to Supabase.',
      );

      debugPrint(
        '[ProviderRegisterScreen] Partnership application flow completed.',
      );

      // These variables are intentionally prepared for the service layer.
      // ignore: unnecessary_statements
      centreAddress;
      // ignore: unnecessary_statements
      contactPerson;
      // ignore: unnecessary_statements
      contactNumber;
    } catch (error, stackTrace) {
      debugPrint(
        '[ProviderRegisterScreen] Partnership application failed: $error',
      );
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) {
        return;
      }

      _showMessage(
        'Unable to submit the partnership application. Please try again.',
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
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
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

  String? _validateLocationName(
    String? value,
    String fieldName,
  ) {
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

          final bool compactHeight = screenHeight < 850;

          final double horizontalPadding =
              (screenWidth * 0.06).clamp(
            20.0,
            30.0,
          );

          final double contentMaxWidth = screenWidth >= 600
              ? AppStyles.authMaxWidth
              : screenWidth;

          final double logoWidth =
              (screenWidth * 0.48).clamp(170.0, 215.0);

          final double bunnyWidth =
              (screenWidth * 0.25).clamp(82.0, 112.0);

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
                    final double availableHeight =
                        safeConstraints.maxHeight;

                    return SingleChildScrollView(
                      controller: _scrollController,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      physics: const ClampingScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: availableHeight,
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
                                  top: compactHeight ? 16 : 22,
                                  bottom: 28,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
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

                                    SizedBox(
                                      height: compactHeight ? 5 : 9,
                                    ),

                                    // ========================================
                                    // HEADER
                                    // ========================================

                                    _buildHeader(
                                      bunnyWidth: bunnyWidth,
                                    ),

                                    const SizedBox(height: 12),

                                    // ========================================
                                    // STEP INDICATOR
                                    // ========================================

                                    _buildStepIndicator(),

                                    SizedBox(
                                      height: compactHeight ? 16 : 20,
                                    ),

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

  Widget _buildHeader({
    required double bunnyWidth,
  }) {
    return SizedBox(
      height: 108,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: EdgeInsets.only(
                right: bunnyWidth * 0.80,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: RichText(
                      maxLines: 1,
                      text: TextSpan(
                        style: AppStyles.pageTitleNavy,
                        children: [
                          const TextSpan(
                            text: 'Partner with ',
                          ),
                          TextSpan(
                            text: 'MomEase',
                            style: TextStyle(
                              color: AppStyles.pink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),

                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Register your recovery centre with MomEase ♥',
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
    const List<String> labels = <String>[
      'Centre',
      'Contact',
      'Review',
    ];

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
        color: completed || active
            ? AppStyles.pink
            : Colors.white,
        border: Border.all(
          color: completed || active
              ? AppStyles.pink
              : AppStyles.softPurple,
          width: 1.3,
        ),
        boxShadow: active
            ? [
                BoxShadow(
                  color: AppStyles.pink.withValues(
                    alpha: 0.15,
                  ),
                  blurRadius: 7,
                ),
              ]
            : null,
      ),
      child: Center(
        child: completed
            ? const Icon(
                Icons.check_rounded,
                color: Colors.white,
                size: 17,
              )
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

  Widget _buildCurrentStep({
    required bool compactHeight,
  }) {
    switch (_currentStep) {
      case 0:
        return _buildCentreStep(
          key: const ValueKey('centre'),
          compactHeight: compactHeight,
        );

      case 1:
        return _buildContactStep(
          key: const ValueKey('contact'),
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

  Widget _buildCentreStep({
    required Key key,
    required bool compactHeight,
  }) {
    final double gap = compactHeight ? 11 : 14;

    return Form(
      key: _centreFormKey,
      child: Column(
        key: key,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle(
            title: 'Centre Information',
            subtitle:
                'Tell us about your recovery centre.',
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
            validator: (value) => _requiredValidator(
              value,
              'your centre address',
            ),
            onSelected: _handleAddressSelected,
          ),

          SizedBox(height: gap),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    _buildLabel('City'),

                    const SizedBox(height: 6),

                    _buildTextField(
                      controller: _cityController,
                      hintText: 'City',
                      icon:
                          Icons.location_city_outlined,
                      textInputAction:
                          TextInputAction.next,
                      validator: (value) =>
                          _validateLocationName(
                        value,
                        'City',
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    _buildLabel('State'),

                    const SizedBox(height: 6),

                    _buildTextField(
                      controller: _stateController,
                      hintText: 'State',
                      icon: Icons.map_outlined,
                      textInputAction:
                          TextInputAction.next,
                      validator: (value) =>
                          _validateLocationName(
                        value,
                        'State',
                      ),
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
            icon:
                Icons.markunread_mailbox_outlined,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            validator: _validatePostcode,
            inputFormatters:
                <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
          ),

          const SizedBox(height: 22),

          _buildPrimaryButton(
            text: 'Next',
            onPressed: _handleNext,
          ),

          const SizedBox(height: 6),

          _buildBackButton(),
        ],
      ),
    );
  }

  // ==========================================================================
  // STEP 2 - CONTACT INFORMATION
  // ==========================================================================

  Widget _buildContactStep({
    required Key key,
    required bool compactHeight,
  }) {
    final double gap = compactHeight ? 11 : 14;

    return Form(
      key: _contactFormKey,
      child: Column(
        key: key,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle(
            title: 'Contact Information',
            subtitle:
                'Provide your centre contact details.',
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
            inputFormatters:
                <TextInputFormatter>[
              FilteringTextInputFormatter.allow(
                RegExp(r'[A-Za-z ]'),
              ),
            ],
          ),

          SizedBox(height: gap),

          _buildLabel('Contact Email'),

          const SizedBox(height: 6),

          _buildTextField(
            controller: _emailController,
            hintText: 'Enter contact email',
            icon: Icons.mail_outline_rounded,
            keyboardType:
                TextInputType.emailAddress,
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
            textInputAction: TextInputAction.done,
            validator: _validatePhone,
            onFieldSubmitted: (_) {
              _handleNext();
            },
            inputFormatters:
                <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(11),
            ],
          ),

          const SizedBox(height: 22),

          _buildPrimaryButton(
            text: 'Review',
            onPressed: _handleNext,
          ),

          const SizedBox(height: 6),

          _buildBackButton(),
        ],
      ),
    );
  }

  // ==========================================================================
  // STEP 3 - REVIEW & SUBMIT
  // ==========================================================================

  Widget _buildReviewStep({
    required Key key,
    required bool compactHeight,
  }) {
    return Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(
          title: 'Review & Submit',
          subtitle:
              'Check your information before submitting your application.',
        ),

        SizedBox(
          height: compactHeight ? 14 : 18,
        ),

        // ====================================================================
        // CENTRE REVIEW
        // ====================================================================

        _buildReviewCard(
          title: 'Centre Information',
          icon: Icons.apartment_rounded,
          onEdit: () => _goToStep(0),
          children: [
            _buildReviewItem(
              'Centre Name',
              _centreNameController.text.trim(),
            ),
            _buildReviewItem(
              'Address',
              _addressController.text.trim(),
            ),
            _buildReviewItem(
              'Location',
              _buildLocationText(),
            ),
          ],
        ),

        const SizedBox(height: 13),

        // ====================================================================
        // CONTACT REVIEW
        // ====================================================================

        _buildReviewCard(
          title: 'Contact Information',
          icon: Icons.person_outline_rounded,
          onEdit: () => _goToStep(1),
          children: [
            _buildReviewItem(
              'Contact Person',
              _contactNameController.text.trim(),
            ),
            _buildReviewItem(
              'Email',
              _emailController.text.trim(),
            ),
            _buildReviewItem(
              'Contact Number',
              _phoneController.text.trim(),
            ),
          ],
        ),

        const SizedBox(height: 14),

        // ====================================================================
        // APPLICATION NOTICE
        // ====================================================================

        _buildApplicationNotice(),

        const SizedBox(height: 14),

        // ====================================================================
        // TERMS
        // ====================================================================

        _buildTermsRow(),

        const SizedBox(height: 18),

        // ====================================================================
        // SUBMIT APPLICATION
        // ====================================================================

        _buildPrimaryButton(
          text: 'Submit Application',
          onPressed: _isLoading
              ? null
              : _handleSubmitApplication,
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
  // APPLICATION NOTICE
  // ==========================================================================

  Widget _buildApplicationNotice() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppStyles.softPurpleBackground,
        borderRadius:
            BorderRadius.circular(AppStyles.cardRadius),
        border: Border.all(
          color:
              AppStyles.softPurple.withValues(alpha: 0.9),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: AppStyles.purple,
            size: 19,
          ),

          const SizedBox(width: 9),

          Expanded(
            child: Text(
              'After approval, you will receive an email to set up your MomEase account and create your password.',
              style: AppStyles.helperText.copyWith(
                color: AppStyles.navy,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // SECTION TITLE
  // ==========================================================================

  Widget _buildSectionTitle({
    required String title,
    required String subtitle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppStyles.sectionTitle,
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: AppStyles.sectionSubtitle,
        ),
      ],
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
    ValueChanged<String>? onFieldSubmitted,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onFieldSubmitted: onFieldSubmitted,
      inputFormatters: inputFormatters,
      autocorrect: false,
      enableSuggestions: true,
      style: AppStyles.inputText,
      decoration: AppStyles.inputDecoration(
        hintText: hintText,
        prefixIcon: icon,
      ),
    );
  }

  // ==========================================================================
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
        color: Colors.white.withValues(
          alpha: 0.72,
        ),
        borderRadius:
            BorderRadius.circular(AppStyles.cardRadius),
        border: Border.all(
          color: AppStyles.fieldBorder.withValues(
            alpha: 0.85,
          ),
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
                  color:
                      AppStyles.softPinkBackground,
                  borderRadius:
                      BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  color: AppStyles.pink,
                  size: 19,
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Text(
                  title,
                  style:
                      AppStyles.reviewCardTitle,
                ),
              ),

              TextButton(
                onPressed: onEdit,
                style:
                    AppStyles.textButtonStyle(),
                child: const Text(
                  'Edit',
                  style: AppStyles.textButton,
                ),
              ),
            ],
          ),

          const SizedBox(height: 11),

          ...children,
        ],
      ),
    );
  }

  Widget _buildReviewItem(
    String label,
    String value,
  ) {
    final String displayValue =
        value.trim().isEmpty ? '-' : value.trim();

    return Padding(
      padding: const EdgeInsets.only(
        bottom: 9,
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(
              label,
              style: AppStyles.reviewLabel,
            ),
          ),

          const SizedBox(width: 7),

          Expanded(
            child: Text(
              displayValue,
              style: AppStyles.reviewValue,
            ),
          ),
        ],
      ),
    );
  }

  String _buildLocationText() {
    final List<String> parts = <String>[
      _cityController.text.trim(),
      _stateController.text.trim(),
      _postcodeController.text.trim(),
    ].where((String value) => value.isNotEmpty).toList();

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
            side: const BorderSide(
              color: Color(0xFFFF9BC4),
              width: 1.2,
            ),
            shape: RoundedRectangleBorder(
              borderRadius:
                  BorderRadius.circular(3),
            ),
            materialTapTargetSize:
                MaterialTapTargetSize.shrinkWrap,
          ),
        ),

        const SizedBox(width: 7),

        Expanded(
          child: Wrap(
            crossAxisAlignment:
                WrapCrossAlignment.center,
            spacing: 3,
            children: [
              const Text(
                'I agree to the',
                style: AppStyles.termsText,
              ),

              InkWell(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) =>
                          const TermsPrivacyScreen(),
                    ),
                  );
                },
                borderRadius:
                    BorderRadius.circular(6),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 3,
                  ),
                  child: Text(
                    'Terms & Privacy Policy',
                    style:
                        AppStyles.textButton.copyWith(
                      color: AppStyles.purple,
                      decoration:
                          TextDecoration.underline,
                      decorationColor:
                          AppStyles.purple,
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
        decoration:
            AppStyles.primaryButtonDecoration(),
        child: ElevatedButton(
          onPressed: onPressed,
          style:
              AppStyles.primaryButtonStyle(),
          child: loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child:
                      CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  text,
                  style:
                      AppStyles.primaryButtonText,
                ),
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
        onPressed:
            _isLoading ? null : _handleBack,
        style: AppStyles.textButtonStyle(),
        child: Text(
          _currentStep == 0
              ? 'Back'
              : 'Previous',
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
        crossAxisAlignment:
            WrapCrossAlignment.center,
        spacing: 4,
        children: [
          const Text(
            'Already have an account?',
            style: AppStyles.bottomText,
          ),

          InkWell(
            onTap: () {
              Navigator.of(context).popUntil(
                (route) => route.isFirst,
              );
            },
            borderRadius:
                BorderRadius.circular(8),
            child: const Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 2,
                vertical: 5,
              ),
              child: Text(
                'Log In',
                style: AppStyles.bottomAction,
              ),
            ),
          ),
        ],
      ),
    );
  }
}