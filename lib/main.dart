import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/supabase_config.dart';
import 'screens/auth/email_verified_screen.dart';
import 'screens/auth/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );

  runApp(const MomEaseApp());
}

class MomEaseApp extends StatefulWidget {
  const MomEaseApp({super.key});

  @override
  State<MomEaseApp> createState() => _MomEaseAppState();
}

class _MomEaseAppState extends State<MomEaseApp> {
  // ===============================================================
  // NAVIGATION
  // ===============================================================

  final GlobalKey<NavigatorState> _navigatorKey =
      GlobalKey<NavigatorState>();

  // ===============================================================
  // SUPABASE AUTH
  // ===============================================================

  late final StreamSubscription<AuthState> _authSubscription;

  bool _emailVerificationScreenShown = false;

  // ===============================================================
  // INIT
  // ===============================================================

  @override
  void initState() {
    super.initState();

    _listenToAuthChanges();
  }

  // ===============================================================
  // AUTH STATE LISTENER
  // ===============================================================

  void _listenToAuthChanges() {
    debugPrint(
      '[APP] Starting Supabase authentication state listener.',
    );

    _authSubscription =
        Supabase.instance.client.auth.onAuthStateChange.listen(
      (AuthState authState) {
        final AuthChangeEvent event = authState.event;
        final Session? session = authState.session;

        debugPrint(
          '[APP] Supabase auth event received: $event',
        );

        // -----------------------------------------------------------
        // EMAIL VERIFICATION CALLBACK
        // -----------------------------------------------------------
        //
        // Supabase emits userUpdated when an existing user's
        // authentication information changes, including email
        // confirmation in the verification flow.
        //
        // We additionally check emailConfirmedAt so the success
        // screen is never shown for an unverified account.
        //
        // Normal password login emits signedIn, so signedIn is
        // intentionally NOT used to show EmailVerifiedScreen.
        // -----------------------------------------------------------

        if (event == AuthChangeEvent.userUpdated) {
          final User? user =
              session?.user ??
              Supabase.instance.client.auth.currentUser;

          if (user?.emailConfirmedAt != null) {
            debugPrint(
              '[APP] Verified email callback detected.',
            );

            _showEmailVerifiedScreen();
          }
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint(
          '[APP] Supabase auth listener error: $error',
        );

        debugPrintStack(
          label: '[APP] Auth listener stack trace',
          stackTrace: stackTrace,
        );
      },
    );
  }

  // ===============================================================
  // EMAIL VERIFIED SCREEN
  // ===============================================================

  void _showEmailVerifiedScreen() {
    if (_emailVerificationScreenShown) {
      debugPrint(
        '[APP] Email Verified screen already shown. '
        'Duplicate navigation ignored.',
      );

      return;
    }

    _emailVerificationScreenShown = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final NavigatorState? navigator =
          _navigatorKey.currentState;

      if (navigator == null) {
        debugPrint(
          '[APP] Navigator is not ready for '
          'Email Verified navigation.',
        );

        _emailVerificationScreenShown = false;
        return;
      }

      debugPrint(
        '[APP] Opening Email Verified screen.',
      );

      navigator.pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (context) {
            return EmailVerifiedScreen(
              onContinueToLogin: _continueToLogin,
            );
          },
        ),
        (route) => false,
      );
    });
  }

  // ===============================================================
  // CONTINUE TO LOGIN
  // ===============================================================

  Future<void> _continueToLogin() async {
    debugPrint(
      '[APP] Continue to Log In selected.',
    );

    try {
      // -------------------------------------------------------------
      // IMPORTANT
      // -------------------------------------------------------------
      //
      // Email verification may return a temporary authenticated
      // session through the Supabase callback.
      //
      // MomEase requires the user to continue through the normal
      // Login screen after verification, so clear that callback
      // session before showing LoginScreen.
      // -------------------------------------------------------------

      if (Supabase.instance.client.auth.currentSession != null) {
        debugPrint(
          '[APP] Clearing verification callback session.',
        );

        await Supabase.instance.client.auth.signOut();

        debugPrint(
          '[APP] Verification callback session cleared.',
        );
      }
    } on AuthException catch (error) {
      debugPrint(
        '[APP] Unable to clear verification session: '
        '${error.message}',
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[APP] Unexpected error while clearing '
        'verification session: $error',
      );

      debugPrintStack(
        label: '[APP] Verification sign-out stack trace',
        stackTrace: stackTrace,
      );
    }

    _emailVerificationScreenShown = false;

    final NavigatorState? navigator =
        _navigatorKey.currentState;

    if (navigator == null) {
      debugPrint(
        '[APP] Navigator is not ready for Login navigation.',
      );

      return;
    }

    debugPrint(
      '[APP] Opening Login screen.',
    );

    navigator.pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (context) => const LoginScreen(),
      ),
      (route) => false,
    );
  }

  // ===============================================================
  // DISPOSE
  // ===============================================================

  @override
  void dispose() {
    _authSubscription.cancel();

    super.dispose();
  }

  // ===============================================================
  // BUILD
  // ===============================================================

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MomEase',
      debugShowCheckedModeBanner: false,

      navigatorKey: _navigatorKey,

      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
      ),

      home: const LoginScreen(),
    );
  }
}