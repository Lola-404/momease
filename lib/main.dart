import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/supabase_config.dart';

import 'screens/auth/login_screen.dart';
import 'screens/auth/provider_set_password_screen.dart';
import 'screens/auth/reset_password_screen.dart';

// ===============================================================
// MAIN
// ===============================================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  debugPrint('[APP] Initializing Supabase.');

  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );

  debugPrint('[APP] Supabase initialized successfully.');

  runApp(const MomEaseApp());
}

// ===============================================================
// MOM EASE APPLICATION
// ===============================================================

class MomEaseApp extends StatefulWidget {
  const MomEaseApp({super.key});

  @override
  State<MomEaseApp> createState() => _MomEaseAppState();
}

class _MomEaseAppState extends State<MomEaseApp> {
  // =============================================================
  // NAVIGATION
  // =============================================================

  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  // =============================================================
  // SUPABASE
  // =============================================================

  SupabaseClient get _supabase => Supabase.instance.client;

  late final StreamSubscription<AuthState> _authSubscription;

  // =============================================================
  // APP LINKS
  // =============================================================

  final AppLinks _appLinks = AppLinks();

  StreamSubscription<Uri>? _appLinksSubscription;

  static const String _callbackScheme = 'io.momease.app';

  static const String _callbackHost = 'login-callback';

  static const String _providerInvitationPath = '/provider-invite';

  // New path for Forgot Password.
  static const String _resetPasswordPath = '/reset-password';

  // =============================================================
  // PROVIDER INVITATION STATE
  // =============================================================

  bool _providerInvitationPending = false;

  bool _checkingProviderInvitation = false;

  bool _providerSetPasswordScreenShown = false;

  bool _providerPasswordSetupCompleted = false;

  Timer? _invitationSessionTimer;

  int _invitationAttempt = 0;

  static const Duration _invitationWait = Duration(seconds: 12);

  // =============================================================
  // PASSWORD RECOVERY STATE
  // =============================================================

  // True only after Supabase emits passwordRecovery.
  bool _passwordRecoveryAuthorized = false;

  // Prevent opening the reset screen multiple times.
  bool _resetPasswordScreenShown = false;

  // =============================================================
  // INITIALIZATION
  // =============================================================

  @override
  void initState() {
    super.initState();

    debugPrint('[APP] MomEase application initialized.');

    _listenToAuthChanges();

    _initializeDeepLinks();
  }

  // =============================================================
  // INITIALIZE DEEP LINKS
  // =============================================================

  Future<void> _initializeDeepLinks() async {
    debugPrint('[DEEP LINK] Initializing deep link listener.');

    // Listen for links received while the app is running.
    _appLinksSubscription = _appLinks.uriLinkStream.listen(
      (Uri uri) {
        debugPrint('[DEEP LINK] Incoming link received.');

        _handleIncomingLink(uri);
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('[DEEP LINK] Listener error: $error');

        debugPrintStack(
          label: '[DEEP LINK] Listener stack trace',
          stackTrace: stackTrace,
        );
      },
    );

    // Check whether the app was opened from a link.
    try {
      final Uri? initialUri = await _appLinks.getInitialLink();

      if (!mounted) return;

      if (initialUri != null) {
        debugPrint('[DEEP LINK] Initial launch link received.');

        _handleIncomingLink(initialUri);
      } else {
        debugPrint('[DEEP LINK] No initial link.');
      }
    } catch (error, stackTrace) {
      debugPrint('[DEEP LINK] Failed to read initial link: $error');

      debugPrintStack(
        label: '[DEEP LINK] Initial link stack trace',
        stackTrace: stackTrace,
      );
    }
  }

  // =============================================================
  // HANDLE INCOMING LINK
  // =============================================================

  void _handleIncomingLink(Uri uri) {
    if (!mounted) return;

    // Never log full callback URLs.
    // They may contain authentication tokens or codes.
    debugPrint(
      '[DEEP LINK] Scheme: ${uri.scheme}, '
      'Host: ${uri.host}, Path: ${uri.path}',
    );

    if (uri.scheme != _callbackScheme || uri.host != _callbackHost) {
      debugPrint('[DEEP LINK] Ignored unrelated deep link.');

      return;
    }

    // -----------------------------------------------------------
    // PROVIDER INVITATION
    // -----------------------------------------------------------

    if (uri.path == _providerInvitationPath) {
      debugPrint('[DEEP LINK] Provider invitation route detected.');

      _handleProviderInvitation(uri);

      return;
    }

    // -----------------------------------------------------------
    // PASSWORD RECOVERY
    // -----------------------------------------------------------

    if (uri.path == _resetPasswordPath) {
      debugPrint('[DEEP LINK] Password recovery route detected.');

      // Do not open the Reset Password screen here.
      //
      // Supabase must validate the recovery credentials
      // and emit AuthChangeEvent.passwordRecovery.
      //
      // The Auth event may arrive before or after this
      // AppLinks event, so navigation is handled by the
      // authentication listener.

      if (_passwordRecoveryAuthorized) {
        debugPrint('[RESET PASSWORD] Recovery already authorized.');

        _showResetPasswordScreen();
      } else {
        debugPrint(
          '[RESET PASSWORD] Waiting for Supabase recovery verification.',
        );
      }

      return;
    }

    // -----------------------------------------------------------
    // NORMAL AUTH CALLBACK
    // -----------------------------------------------------------

    debugPrint('[DEEP LINK] Normal authentication callback detected.');

    // Existing email verification remains independent.
    // Do not open Provider Set Password or Reset Password.
  }

  // =============================================================
  // SUPABASE AUTH LISTENER
  // =============================================================

  void _listenToAuthChanges() {
    debugPrint('[AUTH] Starting authentication state listener.');

    _authSubscription = _supabase.auth.onAuthStateChange.listen(
      (AuthState authState) {
        final AuthChangeEvent event = authState.event;

        final Session? session = authState.session;

        debugPrint('[AUTH] Event received: $event');

        // -------------------------------------------------------
        // SIGNED OUT
        // -------------------------------------------------------

        if (event == AuthChangeEvent.signedOut) {
          debugPrint('[AUTH] User signed out.');

          // Clear password recovery authorization.
          _passwordRecoveryAuthorized = false;
          _resetPasswordScreenShown = false;

          // Preserve existing Provider Invitation behavior.
          if (!_providerPasswordSetupCompleted) {
            _providerInvitationPending = false;
          }

          return;
        }

        // -------------------------------------------------------
        // PASSWORD RECOVERY
        // -------------------------------------------------------

        if (event == AuthChangeEvent.passwordRecovery) {
          debugPrint('[RESET PASSWORD] Password recovery event received.');

          if (session == null || session.isExpired) {
            debugPrint('[RESET PASSWORD] No valid recovery session.');

            _passwordRecoveryAuthorized = false;

            return;
          }

          // Do not interfere with Provider Invitation.
          if (_providerInvitationPending) {
            debugPrint(
              '[RESET PASSWORD] Recovery navigation skipped '
              'during Provider Invitation.',
            );

            return;
          }

          // Authorization comes from Supabase, not from
          // the Deep Link path or a previous login session.
          _passwordRecoveryAuthorized = true;

          debugPrint('[RESET PASSWORD] Recovery session validated.');

          _showResetPasswordScreen();

          return;
        }

        // -------------------------------------------------------
        // PROVIDER INVITATION AUTHENTICATION
        // -------------------------------------------------------

        if (_providerInvitationPending &&
            session != null &&
            (event == AuthChangeEvent.signedIn ||
                event == AuthChangeEvent.initialSession ||
                event == AuthChangeEvent.tokenRefreshed)) {
          debugPrint('[AUTH] Session available for Provider check.');

          unawaited(_checkProviderInvitationAccount());

          return;
        }

        // -------------------------------------------------------
        // USER UPDATED
        // -------------------------------------------------------

        if (event == AuthChangeEvent.userUpdated) {
          debugPrint('[AUTH] User information updated.');
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('[AUTH] Listener error: $error');

        debugPrintStack(
          label: '[AUTH] Listener stack trace',
          stackTrace: stackTrace,
        );
      },
    );
  }

  // =============================================================
  // SHOW RESET PASSWORD SCREEN
  // =============================================================

  void _showResetPasswordScreen() {
    if (!mounted) return;

    if (_resetPasswordScreenShown) {
      debugPrint('[RESET PASSWORD] Screen already shown.');

      return;
    }

    if (!_passwordRecoveryAuthorized) {
      debugPrint('[RESET PASSWORD] Recovery not authorized.');

      return;
    }

    if (_providerInvitationPending) {
      debugPrint('[RESET PASSWORD] Provider Invitation is active.');

      return;
    }

    final Session? session = _supabase.auth.currentSession;

    if (session == null || session.isExpired) {
      debugPrint('[RESET PASSWORD] Valid session unavailable.');

      return;
    }

    _resetPasswordScreenShown = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      // Authorization may have been cleared while waiting
      // for the Navigator to become available.
      if (!_passwordRecoveryAuthorized) {
        _resetPasswordScreenShown = false;
        return;
      }

      final NavigatorState? navigator = _navigatorKey.currentState;

      if (navigator == null) {
        debugPrint('[RESET PASSWORD] Navigator not ready.');

        _resetPasswordScreenShown = false;

        return;
      }

      debugPrint('[RESET PASSWORD] Opening Reset Password screen.');

      navigator.pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (context) => const ResetPasswordScreen(),
        ),
        (route) => false,
      );
    });
  }

  // =============================================================
  // HANDLE PROVIDER INVITATION
  // =============================================================

  void _handleProviderInvitation(Uri uri) {
    debugPrint(
      '[PROVIDER INVITATION] Callback received '
      '(no tokens logged).',
    );

    // Supabase Flutter handles the auth callback;
    // AppLinks only handles routing.
    //
    // Never trust a previously logged-in user as proof
    // of a new invitation.

    _providerInvitationPending = true;

    _providerPasswordSetupCompleted = false;

    _invitationSessionTimer?.cancel();

    final int attempt = ++_invitationAttempt;

    // Auth may arrive shortly after the platform
    // deep-link event.
    //
    // Allow time for Supabase to exchange the
    // invitation credentials.

    _invitationSessionTimer = Timer(_invitationWait, () {
      if (!mounted ||
          attempt != _invitationAttempt ||
          !_providerInvitationPending ||
          _providerSetPasswordScreenShown) {
        return;
      }

      if (_supabase.auth.currentSession == null) {
        debugPrint('[PROVIDER INVITATION] No session after waiting.');

        _providerInvitationPending = false;

        _showInvitationMessage(
          'Invitation authentication did not complete. '
          'Please open a fresh invitation link on this '
          'Android device.',
        );
      } else {
        debugPrint(
          '[PROVIDER INVITATION] Checking session '
          'after wait.',
        );

        unawaited(_checkProviderInvitationAccount());
      }
    });

    if (_supabase.auth.currentSession != null) {
      debugPrint(
        '[PROVIDER INVITATION] Session present; '
        'verifying role.',
      );

      unawaited(_checkProviderInvitationAccount());
    } else {
      debugPrint(
        '[PROVIDER INVITATION] Waiting for Supabase '
        'auth session.',
      );
    }
  }

  // =============================================================
  // SHOW INVITATION MESSAGE
  // =============================================================

  void _showInvitationMessage(String message) {
    if (!mounted) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final context = _navigatorKey.currentContext;

      if (context == null) {
        debugPrint(
          '[PROVIDER INVITATION] Message could not '
          'be displayed.',
        );

        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            duration: const Duration(seconds: 7),
          ),
        );
    });
  }

  // =============================================================
  // CHECK PROVIDER ACCOUNT
  // =============================================================

  Future<void> _checkProviderInvitationAccount() async {
    if (!mounted ||
        !_providerInvitationPending ||
        _checkingProviderInvitation ||
        _providerSetPasswordScreenShown) {
      return;
    }

    _checkingProviderInvitation = true;

    debugPrint('[PROVIDER INVITATION] Checking account.');

    try {
      final User? user = _supabase.auth.currentUser;

      final Session? session = _supabase.auth.currentSession;

      if (user == null || session == null) {
        debugPrint('[PROVIDER INVITATION] No authenticated user.');

        return;
      }

      final String userId = user.id;

      final Map<String, dynamic>? account = await _supabase
          .from('user_accounts')
          .select('role, status')
          .eq('user_id', userId)
          .maybeSingle();

      if (!mounted || !_providerInvitationPending) {
        return;
      }

      // Prevent a stale asynchronous lookup from
      // routing a different authenticated user.

      if (_supabase.auth.currentUser?.id != userId ||
          _supabase.auth.currentSession == null) {
        debugPrint(
          '[PROVIDER INVITATION] Session changed '
          'during check.',
        );

        return;
      }

      if (account == null) {
        debugPrint('[PROVIDER INVITATION] Account not found.');

        return;
      }

      final String role =
          account['role']?.toString().trim().toLowerCase() ?? '';

      final String status =
          account['status']?.toString().trim().toLowerCase() ?? '';

      debugPrint('[PROVIDER INVITATION] Account role: $role');

      debugPrint('[PROVIDER INVITATION] Account status: $status');

      // ---------------------------------------------------------
      // VALIDATE PROVIDER ROLE
      // ---------------------------------------------------------

      if (role != 'confinement_provider') {
        debugPrint(
          '[PROVIDER INVITATION] Rejected: '
          'not a Provider.',
        );

        _providerInvitationPending = false;

        return;
      }

      // ---------------------------------------------------------
      // VALIDATE ACCOUNT STATUS
      // ---------------------------------------------------------

      if (status != 'pending') {
        debugPrint(
          '[PROVIDER INVITATION] Rejected: '
          'account not pending.',
        );

        _providerInvitationPending = false;

        return;
      }

      // ---------------------------------------------------------
      // OPEN SET PASSWORD SCREEN
      // ---------------------------------------------------------

      debugPrint('[PROVIDER INVITATION] Provider account validated.');

      _invitationSessionTimer?.cancel();

      _showProviderSetPasswordScreen();
    } on PostgrestException catch (error) {
      debugPrint(
        '[PROVIDER INVITATION] Database error: '
        '${error.message}',
      );

      _showInvitationMessage(
        'Could not verify Provider account. '
        'Please try again.',
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[PROVIDER INVITATION] Unexpected error: '
        '${error.runtimeType}',
      );

      _showInvitationMessage(
        'Could not process invitation. '
        'Please try again.',
      );

      debugPrintStack(
        label: '[PROVIDER INVITATION] Stack trace',
        stackTrace: stackTrace,
      );
    } finally {
      _checkingProviderInvitation = false;
    }
  }

  // =============================================================
  // SHOW PROVIDER SET PASSWORD SCREEN
  // =============================================================

  void _showProviderSetPasswordScreen() {
    if (!mounted ||
        _providerSetPasswordScreenShown ||
        !_providerInvitationPending) {
      return;
    }

    if (_supabase.auth.currentSession == null) {
      debugPrint(
        '[PROVIDER] Cannot open Set Password '
        'without session.',
      );

      return;
    }

    _providerSetPasswordScreenShown = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final NavigatorState? navigator = _navigatorKey.currentState;

      if (navigator == null) {
        debugPrint('[PROVIDER] Navigator not ready.');

        _providerSetPasswordScreenShown = false;

        return;
      }

      debugPrint('[PROVIDER] Opening Set Password screen.');

      navigator.pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (context) => ProviderSetPasswordScreen(
            onPasswordSet: _completeProviderPasswordSetup,
          ),
        ),
        (route) => false,
      );
    });
  }

  // =============================================================
  // COMPLETE PROVIDER PASSWORD SETUP
  // =============================================================

  Future<void> _completeProviderPasswordSetup() async {
    debugPrint('[PROVIDER] Password setup callback received.');

    // This callback is invoked after the Set Password
    // screen successfully updates the password.
    //
    // Account activation must be completed securely
    // by the backend before Provider login is allowed.

    try {
      _providerPasswordSetupCompleted = true;

      if (_supabase.auth.currentSession != null) {
        await _supabase.auth.signOut();

        debugPrint('[PROVIDER] Setup session signed out.');
      }

      _providerInvitationPending = false;

      _providerSetPasswordScreenShown = false;

      _navigateToLogin();
    } on AuthException catch (error) {
      _providerPasswordSetupCompleted = false;

      debugPrint(
        '[PROVIDER] Sign-out failed: '
        '${error.message}',
      );

      rethrow;
    } catch (error, stackTrace) {
      _providerPasswordSetupCompleted = false;

      debugPrint(
        '[PROVIDER] Completion error: '
        '${error.runtimeType}',
      );

      debugPrintStack(
        label: '[PROVIDER] Completion stack trace',
        stackTrace: stackTrace,
      );

      rethrow;
    }
  }

  // =============================================================
  // NAVIGATE TO LOGIN
  // =============================================================

  void _navigateToLogin() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final NavigatorState? navigator = _navigatorKey.currentState;

      if (navigator == null) {
        debugPrint('[NAVIGATION] Navigator not ready.');

        return;
      }

      debugPrint('[NAVIGATION] Opening Login screen.');

      navigator.pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    });
  }

  // =============================================================
  // DISPOSE
  // =============================================================

  @override
  void dispose() {
    debugPrint('[APP] Disposing application listeners.');

    _authSubscription.cancel();

    _appLinksSubscription?.cancel();

    _invitationSessionTimer?.cancel();

    super.dispose();
  }

  // =============================================================
  // BUILD
  // =============================================================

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

      // Allows reset_password_screen.dart to return
      // to Login using Navigator.pushNamed('/login').
      routes: {'/login': (context) => const LoginScreen()},

      home: const LoginScreen(),
    );
  }
}
