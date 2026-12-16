import 'sos_push_service.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // ===============================================================
  // AUTH REDIRECT
  // ===============================================================

  // Keep existing Pregnant Woman email verification unchanged.
  static const String _emailVerificationRedirect =
      'https://momease-email-verification.kyooi-pb22.workers.dev/email-verified.html';

  // NEW: Password recovery opens MomEase Flutter App.
  //
  // Must also be added in:
  // Supabase Dashboard > Authentication > URL Configuration
  // > Redirect URLs
  static const String _passwordRecoveryRedirect =
      'io.momease.app://login-callback/reset-password';

  // ===============================================================
  // TIMEOUT
  // ===============================================================

  static const Duration _authRequestTimeout = Duration(seconds: 20);

  // ===============================================================
  // CURRENT USER / SESSION
  // ===============================================================

  /// Returns the currently authenticated Supabase user.
  User? get currentUser => _supabase.auth.currentUser;

  /// Returns the current authentication session.
  Session? get currentSession => _supabase.auth.currentSession;

  /// Listen to authentication state changes.
  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;

  // ===============================================================
  // PREGNANT WOMAN REGISTRATION
  // ===============================================================

  /// Register a new Pregnant Woman account.
  ///
  /// Supabase Auth creates the user inside auth.users.
  ///
  /// Metadata is used by the database trigger
  /// on_auth_user_created to create the matching
  /// public.user_accounts record.
  ///
  /// The existing email verification website is preserved.
  Future<AuthResponse> registerPregnantWoman({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
  }) async {
    final String cleanFullName = fullName.trim();
    final String cleanEmail = email.trim();
    final String cleanPhoneNumber = phoneNumber.trim();

    debugPrint(
      '[AUTH] Pregnant Woman registration started for: '
      '$cleanEmail',
    );

    try {
      debugPrint('[AUTH] Calling Supabase signUp...');

      final AuthResponse response = await _supabase.auth
          .signUp(
            email: cleanEmail,
            password: password,
            emailRedirectTo: _emailVerificationRedirect,
            data: {
              'full_name': cleanFullName,
              'phone_number': cleanPhoneNumber,
              'role': 'pregnant_woman',
            },
          )
          .timeout(_authRequestTimeout);

      debugPrint('[AUTH] Supabase signUp completed.');

      if (response.user != null) {
        debugPrint(
          '[AUTH] User created successfully. '
          'User ID: ${response.user!.id}',
        );

        if (response.user!.emailConfirmedAt == null) {
          debugPrint('[AUTH] Email confirmation is required.');
        } else {
          debugPrint('[AUTH] Email is already confirmed.');
        }
      } else {
        debugPrint('[AUTH] signUp completed but no user was returned.');
      }

      if (response.session != null) {
        debugPrint('[AUTH] Registration returned an authenticated session.');
      } else {
        debugPrint(
          '[AUTH] No session returned. '
          'Email verification may be required.',
        );
      }

      return response;
    } on TimeoutException {
      debugPrint(
        '[AUTH] Registration request timed out after '
        '${_authRequestTimeout.inSeconds} seconds.',
      );
      rethrow;
    } on AuthException catch (error) {
      debugPrint('[AUTH] Supabase registration error: ${error.message}');
      rethrow;
    } catch (error, stackTrace) {
      debugPrint('[AUTH] Unexpected registration error: $error');

      debugPrintStack(
        label: '[AUTH] Registration stack trace',
        stackTrace: stackTrace,
      );

      rethrow;
    }
  }

  // ===============================================================
  // LOGIN
  // ===============================================================

  /// Log in using email and password.
  Future<AuthResponse> login({
    required String email,
    required String password,
  }) async {
    final String cleanEmail = email.trim();

    debugPrint('[AUTH] Login started for: $cleanEmail');

    try {
      debugPrint('[AUTH] Calling Supabase signInWithPassword...');

      final AuthResponse response = await _supabase.auth
          .signInWithPassword(email: cleanEmail, password: password)
          .timeout(_authRequestTimeout);

      debugPrint('[AUTH] Supabase login request completed.');

      if (response.user != null && response.session != null) {
        debugPrint('[AUTH] Login successful.');
      } else {
        debugPrint(
          '[AUTH] Login response did not contain '
          'a complete session.',
        );
      }

      return response;
    } on TimeoutException {
      debugPrint(
        '[AUTH] Login request timed out after '
        '${_authRequestTimeout.inSeconds} seconds.',
      );
      rethrow;
    } on AuthException catch (error) {
      debugPrint('[AUTH] Supabase login error: ${error.message}');
      rethrow;
    } catch (error, stackTrace) {
      debugPrint('[AUTH] Unexpected login error: $error');

      debugPrintStack(
        label: '[AUTH] Login stack trace',
        stackTrace: stackTrace,
      );

      rethrow;
    }
  }

  // ===============================================================
  // LOGOUT
  // ===============================================================

  /// Log out the current user.
  Future<void> logout() async {
    debugPrint('[AUTH] Logout started.');

    try {
      await SosPushService.beforeLogout();
      await _supabase.auth.signOut().timeout(_authRequestTimeout);

      debugPrint('[AUTH] Logout completed successfully.');
    } on TimeoutException {
      debugPrint(
        '[AUTH] Logout request timed out after '
        '${_authRequestTimeout.inSeconds} seconds.',
      );
      rethrow;
    } on AuthException catch (error) {
      debugPrint('[AUTH] Supabase logout error: ${error.message}');
      rethrow;
    } catch (error, stackTrace) {
      debugPrint('[AUTH] Unexpected logout error: $error');

      debugPrintStack(
        label: '[AUTH] Logout stack trace',
        stackTrace: stackTrace,
      );

      rethrow;
    }
  }

  // ===============================================================
  // FORGOT PASSWORD
  // ===============================================================

  /// Send a password recovery email.
  ///
  /// By default, Supabase redirects the user to the
  /// MomEase Flutter App's password recovery callback.
  ///
  /// An explicitly supplied redirectTo remains supported
  /// for compatibility with existing callers.
  Future<void> sendPasswordResetEmail({
    required String email,
    String? redirectTo,
  }) async {
    final String cleanEmail = email.trim();

    final String effectiveRedirect =
        (redirectTo != null && redirectTo.trim().isNotEmpty)
        ? redirectTo.trim()
        : _passwordRecoveryRedirect;

    debugPrint('[AUTH] Password reset request started.');

    // Log only the destination, not tokens or passwords.
    debugPrint(
      '[AUTH] Password recovery redirect configured: '
      '$effectiveRedirect',
    );

    try {
      debugPrint('[AUTH] Calling Supabase resetPasswordForEmail...');

      await _supabase.auth
          .resetPasswordForEmail(cleanEmail, redirectTo: effectiveRedirect)
          .timeout(_authRequestTimeout);

      debugPrint('[AUTH] Password reset email request completed.');
    } on TimeoutException {
      debugPrint(
        '[AUTH] Password reset request timed out after '
        '${_authRequestTimeout.inSeconds} seconds.',
      );

      rethrow;
    } on AuthException catch (error) {
      debugPrint(
        '[AUTH] Supabase password reset error: '
        '${error.message}',
      );

      rethrow;
    } catch (error, stackTrace) {
      debugPrint(
        '[AUTH] Unexpected password reset error: '
        '${error.runtimeType}',
      );

      debugPrintStack(
        label: '[AUTH] Password reset stack trace',
        stackTrace: stackTrace,
      );

      rethrow;
    }
  }

  // ===============================================================
  // UPDATE PASSWORD
  // ===============================================================

  /// Update the currently authenticated user's password.
  ///
  /// This is used by the Reset Password screen after
  /// Supabase successfully establishes a recovery session.
  ///
  /// This method does not independently verify that the
  /// session originated from a password recovery link.
  Future<UserResponse> updatePassword({required String newPassword}) async {
    debugPrint('[AUTH] Password update started.');

    try {
      final UserResponse response = await _supabase.auth
          .updateUser(UserAttributes(password: newPassword))
          .timeout(_authRequestTimeout);

      debugPrint('[AUTH] Password updated successfully.');

      return response;
    } on TimeoutException {
      debugPrint(
        '[AUTH] Password update request timed out after '
        '${_authRequestTimeout.inSeconds} seconds.',
      );

      rethrow;
    } on AuthException catch (error) {
      debugPrint(
        '[AUTH] Supabase password update error: '
        '${error.message}',
      );

      rethrow;
    } catch (error, stackTrace) {
      debugPrint(
        '[AUTH] Unexpected password update error: '
        '${error.runtimeType}',
      );

      debugPrintStack(
        label: '[AUTH] Password update stack trace',
        stackTrace: stackTrace,
      );

      rethrow;
    }
  }

  // ===============================================================
  // PROVIDER ACCOUNT ACTIVATION
  // ===============================================================

  /// Activate an invited Confinement Provider account.
  ///
  /// Call only after the Provider successfully sets a password.
  ///
  /// Edge Function: complete-provider-onboarding
  ///
  /// Backend activates:
  /// - public.user_accounts
  /// - public.confinement_centres
  Future<void> activateProviderAccount() async {
    debugPrint('[AUTH] Provider account activation started.');

    try {
      // -----------------------------------------------------------
      // CHECK AUTHENTICATED SESSION
      // -----------------------------------------------------------

      final Session? session = _supabase.auth.currentSession;

      if (session == null) {
        debugPrint(
          '[AUTH] Provider activation denied: '
          'no authenticated session.',
        );

        throw const AuthException(
          'Your invitation session has expired. '
          'Please open your invitation email again.',
        );
      }

      // -----------------------------------------------------------
      // CALL SUPABASE EDGE FUNCTION
      // -----------------------------------------------------------

      debugPrint(
        '[AUTH] Calling complete-provider-onboarding '
        'Edge Function.',
      );

      final FunctionResponse response = await _supabase.functions
          .invoke(
            'complete-provider-onboarding',
            headers: {'Authorization': 'Bearer ${session.accessToken}'},
          )
          .timeout(_authRequestTimeout);

      // -----------------------------------------------------------
      // VALIDATE RESPONSE
      // -----------------------------------------------------------

      if (response.status < 200 || response.status >= 300) {
        debugPrint(
          '[AUTH] Provider activation failed. '
          'HTTP status: ${response.status}',
        );

        throw const AuthException(
          'Unable to activate your Provider account. '
          'Please try again.',
        );
      }

      final dynamic data = response.data;

      if (data is! Map || data['success'] != true) {
        debugPrint(
          '[AUTH] Provider activation returned '
          'an unexpected response.',
        );

        throw const AuthException(
          'Provider activation could not be confirmed. '
          'Please try again.',
        );
      }

      debugPrint('[AUTH] Provider account activated successfully.');
    } on TimeoutException {
      debugPrint(
        '[AUTH] Provider activation timed out after '
        '${_authRequestTimeout.inSeconds} seconds.',
      );

      rethrow;
    } on AuthException catch (error) {
      debugPrint(
        '[AUTH] Provider activation auth error: '
        '${error.message}',
      );

      rethrow;
    } on FunctionException catch (error) {
      debugPrint(
        '[AUTH] Provider activation Edge Function error: '
        '$error',
      );

      rethrow;
    } catch (error, stackTrace) {
      debugPrint(
        '[AUTH] Unexpected Provider activation error: '
        '$error',
      );

      debugPrintStack(
        label: '[AUTH] Provider activation stack trace',
        stackTrace: stackTrace,
      );

      rethrow;
    }
  }
}
