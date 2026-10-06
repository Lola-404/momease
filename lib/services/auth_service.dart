import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // ===============================================================
  // AUTH REDIRECT
  // ===============================================================

  static const String _emailVerificationRedirect =
      'io.momease.app://login-callback/';

  // ===============================================================
  // CURRENT USER / SESSION
  // ===============================================================

  /// Returns the currently authenticated Supabase user.
  User? get currentUser => _supabase.auth.currentUser;

  /// Returns the current authentication session.
  Session? get currentSession => _supabase.auth.currentSession;

  /// Listen to authentication state changes.
  Stream<AuthState> get authStateChanges =>
      _supabase.auth.onAuthStateChange;

  // ===============================================================
  // PREGNANT WOMAN REGISTRATION
  // ===============================================================

  /// Register a new Pregnant Woman account.
  ///
  /// Supabase Auth will create the user inside auth.users.
  ///
  /// The metadata below will be used by the database trigger
  /// `on_auth_user_created` to automatically create the matching
  /// record inside public.user_accounts.
  ///
  /// After registration, Supabase sends an email verification link.
  /// Once the user confirms the email, the verification callback
  /// redirects to the MomEase mobile application.
  Future<AuthResponse> registerPregnantWoman({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
  }) async {
    return await _supabase.auth.signUp(
      email: email.trim(),
      password: password,
      emailRedirectTo: _emailVerificationRedirect,
      data: {
        'full_name': fullName.trim(),
        'phone_number': phoneNumber.trim(),
        'role': 'pregnant_woman',
      },
    );
  }

  // ===============================================================
  // LOGIN
  // ===============================================================

  /// Log in using email and password.
  Future<AuthResponse> login({
    required String email,
    required String password,
  }) async {
    return await _supabase.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  // ===============================================================
  // LOGOUT
  // ===============================================================

  /// Log out the current user.
  Future<void> logout() async {
    await _supabase.auth.signOut();
  }

  // ===============================================================
  // FORGOT PASSWORD
  // ===============================================================

  /// Send password recovery email.
  ///
  /// A redirect URL can be supplied later when the complete
  /// password recovery deep-link flow is configured.
  Future<void> sendPasswordResetEmail({
    required String email,
    String? redirectTo,
  }) async {
    await _supabase.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: redirectTo,
    );
  }

  // ===============================================================
  // UPDATE PASSWORD
  // ===============================================================

  /// Update the authenticated user's password.
  ///
  /// This will be used by the Reset Password screen.
  Future<UserResponse> updatePassword({
    required String newPassword,
  }) async {
    return await _supabase.auth.updateUser(
      UserAttributes(
        password: newPassword,
      ),
    );
  }
}