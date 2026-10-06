import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/auth_service.dart';

class AuthController extends ChangeNotifier {
  final AuthService _authService;

  AuthController({AuthService? authService})
    : _authService = authService ?? AuthService();

  // ===============================================================
  // STATE
  // ===============================================================

  bool _isLoading = false;
  String? _errorMessage;

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  User? get currentUser => _authService.currentUser;

  bool get isLoggedIn => _authService.currentSession != null;

  // ===============================================================
  // PREGNANT WOMAN REGISTRATION
  // ===============================================================

  Future<bool> registerPregnantWoman({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
    required String confirmPassword,
  }) async {
    _clearError();

    final String cleanFullName = fullName.trim();
    final String cleanEmail = email.trim();
    final String cleanPhoneNumber = phoneNumber.trim();

    debugPrint('[AUTH CONTROLLER] Pregnant Woman registration started.');

    // ---------------------------------------------------------------
    // VALIDATION
    // ---------------------------------------------------------------

    debugPrint('[AUTH CONTROLLER] Validating registration details...');

    if (cleanFullName.isEmpty) {
      _errorMessage = 'Please enter your full name.';
      notifyListeners();
      return false;
    }

    if (cleanFullName.length < 2) {
      _errorMessage = 'Full name must contain at least 2 characters.';
      notifyListeners();
      return false;
    }

    if (cleanEmail.isEmpty) {
      _errorMessage = 'Please enter your email address.';
      notifyListeners();
      return false;
    }

    if (!_isValidEmail(cleanEmail)) {
      _errorMessage = 'Please enter a valid email address.';
      notifyListeners();
      return false;
    }

    if (cleanPhoneNumber.isEmpty) {
      _errorMessage = 'Please enter your phone number.';
      notifyListeners();
      return false;
    }

    final String phoneDigits = cleanPhoneNumber.replaceAll(RegExp(r'\D'), '');

    if (phoneDigits.length < 8) {
      _errorMessage = 'Please enter a valid phone number.';
      notifyListeners();
      return false;
    }

    if (password.isEmpty) {
      _errorMessage = 'Please enter your password.';
      notifyListeners();
      return false;
    }

    if (password.length < 8) {
      _errorMessage = 'Password must be at least 8 characters.';
      notifyListeners();
      return false;
    }

    if (!RegExp(r'[A-Z]').hasMatch(password)) {
      _errorMessage = 'Password must include an uppercase letter.';
      notifyListeners();
      return false;
    }

    if (!RegExp(r'[a-z]').hasMatch(password)) {
      _errorMessage = 'Password must include a lowercase letter.';
      notifyListeners();
      return false;
    }

    if (!RegExp(r'[0-9]').hasMatch(password)) {
      _errorMessage = 'Password must include a number.';
      notifyListeners();
      return false;
    }

    if (!RegExp(r'[!@#$%^&*(),.?{}|<>_+=/-]').hasMatch(password)) {
      _errorMessage = 'Password must include a special character.';
      notifyListeners();
      return false;
    }

    if (confirmPassword.isEmpty) {
      _errorMessage = 'Please confirm your password.';
      notifyListeners();
      return false;
    }

    if (password != confirmPassword) {
      _errorMessage = 'Passwords do not match.';
      notifyListeners();
      return false;
    }

    debugPrint('[AUTH CONTROLLER] Registration validation passed.');

    // ---------------------------------------------------------------
    // REGISTRATION REQUEST
    // ---------------------------------------------------------------

    _setLoading(true);

    try {
      debugPrint(
        '[AUTH CONTROLLER] Sending registration request to AuthService...',
      );

      final AuthResponse response = await _authService.registerPregnantWoman(
        fullName: cleanFullName,
        email: cleanEmail,
        phoneNumber: cleanPhoneNumber,
        password: password,
      );

      debugPrint('[AUTH CONTROLLER] Registration response received.');

      if (response.user == null) {
        debugPrint('[AUTH CONTROLLER] Registration failed: no user returned.');

        _errorMessage = 'Unable to create your account. Please try again.';

        return false;
      }

      debugPrint('[AUTH CONTROLLER] Registration successful.');

      if (response.user!.emailConfirmedAt == null) {
        debugPrint('[AUTH CONTROLLER] Email verification is required.');
      } else {
        debugPrint('[AUTH CONTROLLER] Email is already verified.');
      }

      return true;
    } on TimeoutException catch (error, stackTrace) {
      debugPrint('[AUTH CONTROLLER] Registration request timed out: $error');

      debugPrintStack(
        label: '[AUTH CONTROLLER] Registration timeout stack trace',
        stackTrace: stackTrace,
      );

      _errorMessage =
          'The request is taking longer than expected. '
          'Your account may already have been created. '
          'Please check your email for the verification link '
          'before trying again.';

      return false;
    } on AuthException catch (error) {
      debugPrint(
        '[AUTH CONTROLLER] Supabase registration error: '
        '${error.message}',
      );

      _errorMessage = _friendlyRegistrationError(error);

      return false;
    } catch (error, stackTrace) {
      debugPrint('[AUTH CONTROLLER] Unexpected registration error: $error');

      debugPrintStack(
        label: '[AUTH CONTROLLER] Registration stack trace',
        stackTrace: stackTrace,
      );

      _errorMessage =
          'Unable to create your account. '
          'Please check your connection and try again.';

      return false;
    } finally {
      _setLoading(false);

      debugPrint('[AUTH CONTROLLER] Registration process finished.');
    }
  }

  // ===============================================================
  // LOGIN
  // ===============================================================

  Future<bool> login({required String email, required String password}) async {
    _clearError();

    final String cleanEmail = email.trim();

    debugPrint('[AUTH CONTROLLER] Login started.');

    // ---------------------------------------------------------------
    // VALIDATION
    // ---------------------------------------------------------------

    if (cleanEmail.isEmpty) {
      _errorMessage = 'Please enter your email address.';
      notifyListeners();
      return false;
    }

    if (!_isValidEmail(cleanEmail)) {
      _errorMessage = 'Please enter a valid email address.';
      notifyListeners();
      return false;
    }

    if (password.isEmpty) {
      _errorMessage = 'Please enter your password.';
      notifyListeners();
      return false;
    }

    // ---------------------------------------------------------------
    // LOGIN REQUEST
    // ---------------------------------------------------------------

    _setLoading(true);

    try {
      debugPrint('[AUTH CONTROLLER] Sending login request to AuthService...');

      final AuthResponse response = await _authService.login(
        email: cleanEmail,
        password: password,
      );

      debugPrint('[AUTH CONTROLLER] Login response received.');

      // Login is successful only when Supabase returns both
      // an authenticated user and a valid session.
      if (response.user == null || response.session == null) {
        _errorMessage = 'Please verify your email before logging in.';

        return false;
      }

      // Extra session check using AuthService as the source of truth.
      if (_authService.currentSession == null) {
        _errorMessage = 'Unable to create a login session. Please try again.';

        return false;
      }

      debugPrint('[AUTH CONTROLLER] Login successful.');

      return true;
    } on TimeoutException catch (error) {
      debugPrint('[AUTH CONTROLLER] Login request timed out: $error');

      _errorMessage =
          'Login is taking longer than expected. '
          'Please check your connection and try again.';

      return false;
    } on AuthException catch (error) {
      debugPrint('[AUTH CONTROLLER] Supabase login error: ${error.message}');

      _errorMessage = _friendlyAuthError(error);

      return false;
    } catch (error, stackTrace) {
      debugPrint('[AUTH CONTROLLER] Unexpected login error: $error');

      debugPrintStack(
        label: '[AUTH CONTROLLER] Login stack trace',
        stackTrace: stackTrace,
      );

      _errorMessage =
          'Something went wrong. '
          'Please check your connection and try again.';

      return false;
    } finally {
      _setLoading(false);

      debugPrint('[AUTH CONTROLLER] Login process finished.');
    }
  }

  // ===============================================================
  // FORGOT PASSWORD
  // ===============================================================

  Future<bool> sendPasswordResetEmail({required String email}) async {
    _clearError();

    final String cleanEmail = email.trim();

    debugPrint('[AUTH CONTROLLER] Password reset request started.');

    // ---------------------------------------------------------------
    // VALIDATION
    // ---------------------------------------------------------------

    if (cleanEmail.isEmpty) {
      _errorMessage = 'Please enter your registered email address.';
      notifyListeners();
      return false;
    }

    if (!_isValidEmail(cleanEmail)) {
      _errorMessage = 'Please enter a valid email address.';
      notifyListeners();
      return false;
    }

    // ---------------------------------------------------------------
    // SEND RESET EMAIL
    // ---------------------------------------------------------------

    _setLoading(true);

    try {
      debugPrint('[AUTH CONTROLLER] Requesting password reset email...');

      await _authService.sendPasswordResetEmail(email: cleanEmail);

      debugPrint('[AUTH CONTROLLER] Password reset request completed.');

      return true;
    } on TimeoutException catch (error) {
      debugPrint('[AUTH CONTROLLER] Password reset request timed out: $error');

      _errorMessage =
          'The reset request is taking longer than expected. '
          'Please check your email before trying again.';

      return false;
    } on AuthException catch (error) {
      debugPrint(
        '[AUTH CONTROLLER] Supabase password reset error: '
        '${error.message}',
      );

      _errorMessage = _friendlyPasswordResetError(error);

      return false;
    } catch (error, stackTrace) {
      debugPrint('[AUTH CONTROLLER] Unexpected password reset error: $error');

      debugPrintStack(
        label: '[AUTH CONTROLLER] Password reset stack trace',
        stackTrace: stackTrace,
      );

      _errorMessage =
          'Unable to send the reset link. '
          'Please check your connection and try again.';

      return false;
    } finally {
      _setLoading(false);

      debugPrint('[AUTH CONTROLLER] Password reset process finished.');
    }
  }

  // ===============================================================
  // UPDATE PASSWORD
  // ===============================================================

  Future<bool> updatePassword({
    required String newPassword,
    required String confirmPassword,
  }) async {
    _clearError();

    debugPrint('[AUTH CONTROLLER] Password update started.');

    // ---------------------------------------------------------------
    // VALIDATION
    // ---------------------------------------------------------------

    if (newPassword.isEmpty) {
      _errorMessage = 'Please enter your new password.';
      notifyListeners();
      return false;
    }

    if (newPassword.length < 8) {
      _errorMessage = 'Password must be at least 8 characters.';
      notifyListeners();
      return false;
    }

    if (!RegExp(r'[A-Z]').hasMatch(newPassword)) {
      _errorMessage = 'Password must include an uppercase letter.';
      notifyListeners();
      return false;
    }

    if (!RegExp(r'[a-z]').hasMatch(newPassword)) {
      _errorMessage = 'Password must include a lowercase letter.';
      notifyListeners();
      return false;
    }

    if (!RegExp(r'[0-9]').hasMatch(newPassword)) {
      _errorMessage = 'Password must include a number.';
      notifyListeners();
      return false;
    }

    if (!RegExp(r'[!@#$%^&*(),.?{}|<>_+=/-]').hasMatch(newPassword)) {
      _errorMessage = 'Password must include a special character.';
      notifyListeners();
      return false;
    }

    if (confirmPassword.isEmpty) {
      _errorMessage = 'Please confirm your new password.';
      notifyListeners();
      return false;
    }

    if (newPassword != confirmPassword) {
      _errorMessage = 'Passwords do not match.';
      notifyListeners();
      return false;
    }

    // ---------------------------------------------------------------
    // UPDATE PASSWORD
    // ---------------------------------------------------------------

    _setLoading(true);

    try {
      debugPrint('[AUTH CONTROLLER] Sending password update request...');

      final UserResponse response = await _authService.updatePassword(
        newPassword: newPassword,
      );

      if (response.user == null) {
        _errorMessage = 'Unable to update your password. Please try again.';

        return false;
      }

      debugPrint('[AUTH CONTROLLER] Password updated successfully.');

      return true;
    } on TimeoutException catch (error) {
      debugPrint('[AUTH CONTROLLER] Password update timed out: $error');

      _errorMessage =
          'The password update is taking longer than expected. '
          'Please check your connection and try again.';

      return false;
    } on AuthException catch (error) {
      debugPrint(
        '[AUTH CONTROLLER] Supabase password update error: '
        '${error.message}',
      );

      _errorMessage = error.message;

      return false;
    } catch (error, stackTrace) {
      debugPrint('[AUTH CONTROLLER] Unexpected password update error: $error');

      debugPrintStack(
        label: '[AUTH CONTROLLER] Password update stack trace',
        stackTrace: stackTrace,
      );

      _errorMessage =
          'Unable to update your password. '
          'Please check your connection and try again.';

      return false;
    } finally {
      _setLoading(false);

      debugPrint('[AUTH CONTROLLER] Password update process finished.');
    }
  }

  // ===============================================================
  // LOGOUT
  // ===============================================================

  Future<bool> logout() async {
    _clearError();
    _setLoading(true);

    debugPrint('[AUTH CONTROLLER] Logout started.');

    try {
      await _authService.logout();

      debugPrint('[AUTH CONTROLLER] Logout successful.');

      return true;
    } on TimeoutException catch (error) {
      debugPrint('[AUTH CONTROLLER] Logout request timed out: $error');

      _errorMessage =
          'Logout is taking longer than expected. Please try again.';

      return false;
    } on AuthException catch (error) {
      debugPrint('[AUTH CONTROLLER] Supabase logout error: ${error.message}');

      _errorMessage = error.message;

      return false;
    } catch (error, stackTrace) {
      debugPrint('[AUTH CONTROLLER] Unexpected logout error: $error');

      debugPrintStack(
        label: '[AUTH CONTROLLER] Logout stack trace',
        stackTrace: stackTrace,
      );

      _errorMessage = 'Unable to log out. Please try again.';

      return false;
    } finally {
      _setLoading(false);

      debugPrint('[AUTH CONTROLLER] Logout process finished.');
    }
  }

  // ===============================================================
  // CLEAR ERROR
  // ===============================================================

  void clearError() {
    _clearError();
    notifyListeners();
  }

  // ===============================================================
  // PRIVATE STATE METHODS
  // ===============================================================

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
  }

  // ===============================================================
  // EMAIL VALIDATION
  // ===============================================================

  bool _isValidEmail(String email) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
  }

  // ===============================================================
  // REGISTRATION ERROR MESSAGES
  // ===============================================================

  String _friendlyRegistrationError(AuthException error) {
    final String message = error.message.toLowerCase();

    if (message.contains('already registered') ||
        message.contains('already exists') ||
        message.contains('user already registered')) {
      return 'An account with this email already exists.';
    }

    if (message.contains('invalid email')) {
      return 'Please enter a valid email address.';
    }

    if (message.contains('password') &&
        (message.contains('weak') ||
            message.contains('short') ||
            message.contains('characters'))) {
      return 'Your password is too weak. '
          'Please choose a stronger password.';
    }

    if (message.contains('signup is disabled') ||
        message.contains('signups not allowed')) {
      return 'Account registration is currently unavailable.';
    }

    if (message.contains('too many requests') ||
        message.contains('rate limit')) {
      return 'Too many registration attempts. '
          'Please try again later.';
    }

    if (message.contains('database error')) {
      return 'Unable to create your account profile. '
          'Please try again.';
    }

    if (message.contains('confirmation email') ||
        message.contains('error sending email')) {
      return 'Unable to send the verification email. '
          'Please try again.';
    }

    return error.message;
  }

  // ===============================================================
  // LOGIN ERROR MESSAGES
  // ===============================================================

  String _friendlyAuthError(AuthException error) {
    final String message = error.message.toLowerCase();

    if (message.contains('email not confirmed') ||
        message.contains('email not verified')) {
      return 'Please verify your email before logging in.';
    }

    if (message.contains('invalid login credentials')) {
      return 'Incorrect email or password.';
    }

    if (message.contains('too many requests') ||
        message.contains('rate limit')) {
      return 'Too many attempts. Please try again later.';
    }

    return error.message;
  }

  // ===============================================================
  // PASSWORD RESET ERROR MESSAGES
  // ===============================================================

  String _friendlyPasswordResetError(AuthException error) {
    final String message = error.message.toLowerCase();

    if (message.contains('too many requests') ||
        message.contains('rate limit')) {
      return 'Too many reset requests. Please try again later.';
    }

    if (message.contains('invalid email')) {
      return 'Please enter a valid email address.';
    }

    return error.message;
  }
}
