import 'services/medication_service.dart';
import 'screens/pregnant_woman/medication_reminder_screen.dart';
import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/supabase_config.dart';
import 'services/premium_service.dart';
import 'services/sos_push_service.dart';
import 'services/education_post_links.dart';
import 'models/education_model.dart';
import 'screens/pregnant_woman/education_detail_screen.dart';
import 'widgets/snackbar.dart';
import 'widgets/confirmation_dialog.dart';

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
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(SosPushService.initialize());
  });
}

// ===============================================================
// MOMEASE APPLICATION
// ===============================================================

class MomEaseApp extends StatefulWidget {
  const MomEaseApp({super.key});

  @override
  State<MomEaseApp> createState() => _MomEaseAppState();
}

class _MomEaseAppState extends State<MomEaseApp> with WidgetsBindingObserver {
  // =============================================================
  // NAVIGATION
  // =============================================================

  Timer? _medicationTimer;
  bool _medicationChecking=false;
  Future<void> _checkMedication() async {
    if(!mounted || _medicationChecking || WidgetsBinding.instance.lifecycleState!=AppLifecycleState.resumed || _supabase.auth.currentUser==null || _supabase.auth.currentSession?.isExpired!=false || _providerInvitationPending || _passwordRecoveryLinkReceived)return;
    final ctx=_navigatorKey.currentContext;
    if(ctx==null)return;
    final uid=_supabase.auth.currentUser!.id;
    _medicationChecking=true;
    try {
      final rows=await MedicationService.due();
      if(rows.isNotEmpty && mounted && ctx.mounted && _supabase.auth.currentUser?.id==uid && WidgetsBinding.instance.lifecycleState==AppLifecycleState.resumed) await showMedicationIntake(ctx,rows.first);
    } catch (_) { /* Retry on the next foreground check. */ }
    finally {_medicationChecking=false;}
  }
  final GlobalKey<NavigatorState> _navigatorKey = SosPushService.navigator;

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

  // Learn Hub shared posts. Kept separate from authentication and payment links.
  String? _pendingLearnResourceId;
  Timer? _pendingLearnTimer;
  bool _openingLearnResource = false;
  bool _checkingSharedClipboard = false;
  bool _showingClipboardPrompt = false;

  // A clipboard COPY EVENT, not a post ID, is marked handled.
  // Android ClipDescription timestamp changes on a new copy, even if its text
  // is identical. On devices without a timestamp, use the manual Home action.
  static const MethodChannel _clipboardEvents =
      MethodChannel('com.example.momease/clipboard_links');
  static const String _lastClipboardEventKey =
      'momease_last_handled_clipboard_event_v2';


  // =============================================================
  // AUTH CALLBACK
  // =============================================================

  static const String _callbackHost = 'login-callback';

  static const String _providerInvitationPath = '/provider-invite';

  static const String _resetPasswordPath = '/reset-password';

  // =============================================================
  // PAYPAL CALLBACK
  // =============================================================

  static const String _paypalSuccessHost = 'paypal-success';

  static const String _paypalCancelHost = 'paypal-cancel';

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

  /// True when MomEase receives:
  ///
  /// io.momease.app://login-callback/reset-password
  bool _passwordRecoveryLinkReceived = false;

  /// True after Supabase confirms password recovery.
  bool _passwordRecoveryAuthorized = false;

  /// Prevent duplicate navigation.
  bool _resetPasswordScreenShown = false;

  /// Short retry timer used because Android AppLinks and
  /// Supabase recovery authentication may complete at slightly
  /// different times when the app is resumed from email.
  Timer? _passwordRecoveryTimer;

  int _passwordRecoveryAttempt = 0;

  static const int _maxPasswordRecoveryAttempts = 20;

  static const Duration _passwordRecoveryRetryInterval = Duration(
    milliseconds: 300,
  );

  // =============================================================
  // PAYPAL PAYMENT STATE
  // =============================================================

  /// PayPal order approved by the buyer.
  ///
  /// IMPORTANT:
  /// PayPal approval does NOT mean payment is completed.
  /// The Supabase backend must still securely capture and
  /// verify the PayPal order.
  String? _pendingPayPalOrderId;

  /// Prevent duplicate processing if Android/browser sends the
  /// same callback more than once.
  bool _handlingPayPalCallback = false;

  // =============================================================
  // INITIALIZATION
  // =============================================================

  @override
  void initState() {
    super.initState();

    debugPrint('[APP] MomEase application initialized.');

    WidgetsBinding.instance.addObserver(this);

    _listenToAuthChanges();

    _initializeDeepLinks();
    _medicationTimer=Timer.periodic(const Duration(seconds: 15),(_)=>unawaited(_checkMedication()));

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_checkCopiedPostLink());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_checkCopiedPostLink());
      unawaited(_checkMedication());
    }
  }

  // A clipboard prompt must never appear on the Login screen or without
  // a valid authenticated session. Never mark an event handled while logged out.
  bool get _canPromptForCopiedPost {
    final session = _supabase.auth.currentSession;
    return session != null &&
        !session.isExpired &&
        _supabase.auth.currentUser != null;
  }

  // Only prompt once per actual clipboard copy event. A resumed app or a
  // reopened screen does not represent another copy. The explicit Home button
  // can always open the currently copied post without prompting.
  Future<void> _checkCopiedPostLink() async {
    if (!mounted || !_canPromptForCopiedPost ||
        _checkingSharedClipboard || _showingClipboardPrompt ||
        _pendingLearnResourceId != null || _openingLearnResource ||
        _providerInvitationPending || _passwordRecoveryLinkReceived ||
        _handlingPayPalCallback) {
      return;
    }

    _checkingSharedClipboard = true;
    try {
      final snapshot = await _clipboardEvents.invokeMapMethod<String, dynamic>(
        'getClipboardSnapshot',
      );
      if (!mounted || !_canPromptForCopiedPost || snapshot == null) return;
      final copiedText = (snapshot['text'] ?? '').toString().trim();
      if (copiedText.isEmpty) return;
      final resourceId = EducationPostLinks.resourceIdFromText(copiedText);
      if (resourceId == null) return;

      // Android 8+ provides the clipboard item's timestamp. This is not
      // a polling timer and does not require a background clipboard service.
      final copiedAt = snapshot['timestamp'];
      final timestamp = copiedAt is num ? copiedAt.toInt() : 0;
      final eventId = timestamp > 0
          ? 'copy:$timestamp:$resourceId'
          : 'fallback:$resourceId';
      if (!mounted || !_canPromptForCopiedPost ||
          _pendingLearnResourceId != null ||
          _providerInvitationPending || _passwordRecoveryLinkReceived ||
          _handlingPayPalCallback) {
        return;
      }

      final prefs = await SharedPreferences.getInstance();
      if (!mounted || !_canPromptForCopiedPost ||
          prefs.getString(_lastClipboardEventKey) == eventId) {
        return;
      }
      final dialogContext = _navigatorKey.currentContext;
      if (dialogContext == null || !_canPromptForCopiedPost) return;

      // A failed persistence write should not lead to repeated prompts.
      if (!await prefs.setString(_lastClipboardEventKey, eventId)) return;
      if (!mounted || !_canPromptForCopiedPost) return;
      _showingClipboardPrompt = true;
      debugPrint('[LEARN LINK] New clipboard event detected.');
      final shouldOpen = await MomEaseConfirmationDialog.show(
        dialogContext,
        title: 'Open shared post?',
        message: 'A MomEase Learn post link was copied. '
            'Would you like to view it?',
        confirmText: 'View post',
        cancelText: 'Not now',
      );
      if (mounted && shouldOpen && _canPromptForCopiedPost &&
          !_providerInvitationPending &&
          !_passwordRecoveryLinkReceived && !_handlingPayPalCallback) {
        _pendingLearnResourceId = resourceId;
        _tryOpenSharedLearnResource();
      }
    } on PlatformException catch (error) {
      debugPrint('[LEARN LINK] Clipboard unavailable: ${error.code}');
    } catch (error) {
      debugPrint('[LEARN LINK] Clipboard check failed: ${error.runtimeType}');
    } finally {
      _checkingSharedClipboard = false;
      _showingClipboardPrompt = false;
    }
  }

  // =============================================================
  // INITIALIZE DEEP LINKS
  // =============================================================

  Future<void> _initializeDeepLinks() async {
    debugPrint('[DEEP LINK] Initializing deep link listener.');

    // -----------------------------------------------------------
    // APP ALREADY RUNNING / BACKGROUND
    // -----------------------------------------------------------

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

    // -----------------------------------------------------------
    // COLD START
    // -----------------------------------------------------------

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
      debugPrint(
        '[DEEP LINK] Failed to read initial link: '
        '$error',
      );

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

    // Handle only Learn Hub post URLs here; all other callbacks continue
    // through the original PayPal / invitation / recovery handlers below.
    final learnId = EducationPostLinks.resourceIdFromUri(uri);
    if (learnId != null) {
      _pendingLearnResourceId = learnId;
      _tryOpenSharedLearnResource();
      return;
    }

    // Never log the complete callback URL because it may contain
    // authentication or payment information.
    debugPrint(
      '[DEEP LINK] Scheme: ${uri.scheme}, '
      'Host: ${uri.host}, '
      'Path: ${uri.path}',
    );

    // -----------------------------------------------------------
    // VALIDATE MOMEASE SCHEME
    // -----------------------------------------------------------

    if (uri.scheme != _callbackScheme) {
      debugPrint(
        '[DEEP LINK] '
        'Ignored unrelated deep link scheme.',
      );

      return;
    }

    // -----------------------------------------------------------
    // PAYPAL PAYMENT SUCCESS
    // -----------------------------------------------------------

    if (uri.host == _paypalSuccessHost) {
      debugPrint(
        '[PAYPAL] '
        'PayPal approval callback detected.',
      );

      unawaited(_handlePayPalSuccess(uri));

      return;
    }

    // -----------------------------------------------------------
    // PAYPAL PAYMENT CANCELLED
    // -----------------------------------------------------------

    if (uri.host == _paypalCancelHost) {
      debugPrint(
        '[PAYPAL] '
        'PayPal cancellation callback detected.',
      );

      _handlePayPalCancel();

      return;
    }

    // -----------------------------------------------------------
    // AUTH CALLBACK VALIDATION
    // -----------------------------------------------------------

    if (uri.host != _callbackHost) {
      debugPrint(
        '[DEEP LINK] '
        'Ignored unrelated MomEase callback.',
      );

      return;
    }

    // -----------------------------------------------------------
    // PROVIDER INVITATION
    // -----------------------------------------------------------

    if (uri.path == _providerInvitationPath) {
      debugPrint(
        '[DEEP LINK] '
        'Provider invitation route detected.',
      );

      _handleProviderInvitation(uri);

      return;
    }

    // -----------------------------------------------------------
    // PASSWORD RECOVERY
    // -----------------------------------------------------------

    if (uri.path == _resetPasswordPath) {
      debugPrint(
        '[DEEP LINK] '
        'Password recovery route detected.',
      );

      _passwordRecoveryLinkReceived = true;

      debugPrint(
        '[RESET PASSWORD] '
        'Recovery link received.',
      );

      // First immediate check.
      _tryOpenResetPasswordScreen();

      // Android may resume MomEase before Supabase has completely
      // processed the recovery credentials. Start a short retry
      // window so the user does not have to close/reopen the app.
      _startPasswordRecoveryReadinessCheck();

      return;
    }

    // -----------------------------------------------------------
    // NORMAL AUTH CALLBACK
    // -----------------------------------------------------------

    debugPrint(
      '[DEEP LINK] '
      'Normal authentication callback detected.',
    );

    // Existing email verification remains independent.
  }

  // Learn post navigation never removes other routes or changes auth state.
  void _tryOpenSharedLearnResource() {
    if (!mounted || _openingLearnResource || _pendingLearnResourceId == null ||
        _providerInvitationPending || _passwordRecoveryLinkReceived ||
        _handlingPayPalCallback) {
      return;
    }
    if (_supabase.auth.currentSession == null ||
        _navigatorKey.currentState == null) {
      // Preserve the pending post until an authenticated session is ready.
      _pendingLearnTimer ??= Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted || _pendingLearnResourceId == null) {
          timer.cancel();
          _pendingLearnTimer = null;
          return;
        }
        if (_supabase.auth.currentSession != null &&
            !_providerInvitationPending && !_passwordRecoveryLinkReceived &&
            !_handlingPayPalCallback && _navigatorKey.currentState != null) {
          timer.cancel();
          _pendingLearnTimer = null;
          _tryOpenSharedLearnResource();
        }
      });
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_openSharedLearnResource());
    });
  }

  Future<void> _openSharedLearnResource() async {
    if (!mounted || _openingLearnResource || _pendingLearnResourceId == null ||
        _providerInvitationPending || _passwordRecoveryLinkReceived ||
        _handlingPayPalCallback) {
      return;
    }
    final id = _pendingLearnResourceId!;
    _pendingLearnResourceId = null;
    _pendingLearnTimer?.cancel();
    _pendingLearnTimer = null;
    _openingLearnResource = true;
    try {
      final row = await _supabase.from('educational_resources').select()
          .eq('resource_id', id).eq('status', 'published').maybeSingle();
      if (!mounted) return;
      final navigator = _navigatorKey.currentState;
      final context = _navigatorKey.currentContext;
      if (row == null) {
        if (context != null) {
          MomEaseSnackBar.showError(context,
              message: 'This learning post is unavailable.');
        }
      } else if (navigator != null && !_providerInvitationPending &&
          !_passwordRecoveryLinkReceived && !_handlingPayPalCallback &&
          _supabase.auth.currentSession != null) {
        await navigator.push(MaterialPageRoute<void>(
          builder: (_) => EducationDetailScreen(
            resource: EducationResource.fromJson(row),
          ),
        ));
      }
    } catch (error) {
      debugPrint('[LEARN LINK] Unable to open post: ${error.runtimeType}');
      final context = _navigatorKey.currentContext;
      if (mounted && context != null) {
        MomEaseSnackBar.showError(context,
            message: 'Unable to open learning post.');
      }
    } finally {
      _openingLearnResource = false;
      if (_pendingLearnResourceId != null) _tryOpenSharedLearnResource();
    }
  }

  // =============================================================
  // HANDLE PAYPAL SUCCESS CALLBACK
  // =============================================================

  Future<void> _handlePayPalSuccess(Uri uri) async {
    if (!mounted) return;

    if (_handlingPayPalCallback) {
      debugPrint(
        '[PAYPAL] '
        'Callback is already being handled.',
      );

      return;
    }

    final String orderId = uri.queryParameters['orderId']?.trim() ?? '';

    if (orderId.isEmpty) {
      debugPrint(
        '[PAYPAL] '
        'Rejected success callback: PayPal Order ID is missing.',
      );

      _showPayPalMessage(
        'MomEase could not identify this PayPal payment. '
        'Please return to Premium and check your payment status.',
      );

      return;
    }

    final Session? session = _supabase.auth.currentSession;

    if (session == null || session.isExpired) {
      debugPrint(
        '[PAYPAL] '
        'Payment callback received without a valid MomEase session.',
      );

      _showPayPalMessage(
        'Your PayPal approval was received, but your MomEase session '
        'is no longer active. Please log in again to check your '
        'Premium status.',
      );

      return;
    }

    _handlingPayPalCallback = true;
    _pendingPayPalOrderId = orderId;

    debugPrint('[PAYPAL] PayPal Order ID received successfully.');

    debugPrint('[PAYPAL] Starting secure backend capture.');

    _showPayPalMessage(
      'PayPal approval received. Confirming your payment securely...',
    );

    try {
      final PremiumPaymentResult result = await PremiumService.instance
          .capturePendingPayPalOrder(orderId: orderId);

      if (!mounted) return;

      if (!result.premiumActive) {
        throw const PremiumException(
          'Payment was received, but Premium activation could not be '
          'confirmed. Please check your Premium status.',
        );
      }

      _pendingPayPalOrderId = null;

      debugPrint(
        '[PAYPAL] Payment captured successfully. '
        'Payment ID: ${result.paymentId}, '
        'Subscription ID: ${result.subscriptionId}.',
      );

      debugPrint('[PAYPAL] MomEase Premium is ACTIVE.');

      _showPayPalMessage(
        result.alreadyCompleted
            ? 'MomEase Premium is already active for your account.'
            : 'Payment successful! MomEase Premium is now active.',
      );
    } on PremiumException catch (error) {
      debugPrint(
        '[PAYPAL] Secure payment confirmation failed: ${error.message}',
      );

      if (!mounted) return;

      _showPayPalMessage(error.message);
    } catch (error, stackTrace) {
      debugPrint('[PAYPAL] Unexpected payment confirmation error: $error');

      debugPrintStack(
        label: '[PAYPAL] Capture stack trace',
        stackTrace: stackTrace,
      );

      if (!mounted) return;

      _showPayPalMessage(
        'MomEase could not confirm the PayPal payment. '
        'Please check your Premium status before trying again.',
      );
    } finally {
      _handlingPayPalCallback = false;

      debugPrint('[PAYPAL] Callback processing finished.');
    }
  }

  // =============================================================
  // HANDLE PAYPAL CANCEL CALLBACK
  // =============================================================

  void _handlePayPalCancel() {
    if (!mounted) return;

    debugPrint(
      '[PAYPAL] '
      'User returned from a cancelled PayPal checkout.',
    );

    _pendingPayPalOrderId = null;
    _handlingPayPalCallback = false;

    PremiumService.instance.resetPendingPayment();

    _showPayPalMessage(
      'PayPal payment was cancelled. '
      'No Premium payment was completed.',
    );
  }

  // =============================================================
  // SHOW PAYPAL MESSAGE
  // =============================================================

  void _showPayPalMessage(String message) {
    if (!mounted) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final BuildContext? context = _navigatorKey.currentContext;

      if (context == null) {
        debugPrint(
          '[PAYPAL] '
          'Message could not be displayed: '
          'Navigator context unavailable.',
        );

        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            duration: const Duration(seconds: 6),
          ),
        );
    });
  }

  // =============================================================
  // SUPABASE AUTH LISTENER
  // =============================================================

  void _listenToAuthChanges() {
    debugPrint(
      '[AUTH] '
      'Starting authentication state listener.',
    );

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

          _clearPasswordRecoveryState();

          // Clear temporary PayPal callback state.
          _pendingPayPalOrderId = null;

          _handlingPayPalCallback = false;

          PremiumService.instance.resetPendingPayment();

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
          debugPrint(
            '[RESET PASSWORD] '
            'Password recovery event received.',
          );

          if (session == null || session.isExpired) {
            debugPrint(
              '[RESET PASSWORD] '
              'Recovery event has no valid session.',
            );

            _passwordRecoveryAuthorized = false;

            return;
          }

          if (_providerInvitationPending) {
            debugPrint(
              '[RESET PASSWORD] '
              'Provider Invitation is active. '
              'Recovery navigation skipped.',
            );

            return;
          }

          // A verified Supabase passwordRecovery event is sufficient
          // to identify this as a recovery flow, even when Android
          // delivers the URI before/after the auth event.
          _passwordRecoveryLinkReceived = true;
          _passwordRecoveryAuthorized = true;

          debugPrint(
            '[RESET PASSWORD] '
            'Recovery session validated; navigation requested.',
          );

          _tryOpenResetPasswordScreen();

          return;
        }

        // -------------------------------------------------------
        // RECOVERY SESSION MAY BECOME AVAILABLE DURING RESUME
        // -------------------------------------------------------

        if (_passwordRecoveryLinkReceived &&
            session != null &&
            !session.isExpired &&
            !_resetPasswordScreenShown) {
          debugPrint(
            '[RESET PASSWORD] '
            'Valid session detected while recovery is pending.',
          );

          // Do not treat a random existing login session as
          // authorization immediately. The passwordRecovery event
          // remains the preferred authorization signal.
          //
          // The readiness timer below provides the fallback for
          // Android resume timing.
          _tryOpenResetPasswordScreen();
        }

        // -------------------------------------------------------
        // PROVIDER INVITATION AUTHENTICATION
        // -------------------------------------------------------

        if (_providerInvitationPending &&
            session != null &&
            (event == AuthChangeEvent.signedIn ||
                event == AuthChangeEvent.initialSession ||
                event == AuthChangeEvent.tokenRefreshed)) {
          debugPrint(
            '[AUTH] '
            'Session available for Provider check.',
          );

          unawaited(_checkProviderInvitationAccount());

          return;
        }

        // On a fresh sign-in, offer a not-yet-handled copied Learn post.
        // This check is a no-op for logged-out or expired sessions.
        if (event == AuthChangeEvent.signedIn &&
            session != null && !session.isExpired &&
            !_providerInvitationPending && !_passwordRecoveryLinkReceived) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) unawaited(_checkCopiedPostLink());
          });
        }

        // A shared Learn link can open only after login has a valid session.
        if (session != null && !session.isExpired &&
            _pendingLearnResourceId != null) {
          _tryOpenSharedLearnResource();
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
  // PASSWORD RECOVERY READINESS CHECK
  // =============================================================

  void _startPasswordRecoveryReadinessCheck() {
    _passwordRecoveryTimer?.cancel();

    _passwordRecoveryAttempt = 0;

    debugPrint(
      '[RESET PASSWORD] '
      'Starting recovery readiness check.',
    );

    _passwordRecoveryTimer = Timer.periodic(_passwordRecoveryRetryInterval, (
      Timer timer,
    ) {
      if (!mounted) {
        timer.cancel();

        return;
      }

      if (!_passwordRecoveryLinkReceived) {
        debugPrint(
          '[RESET PASSWORD] '
          'Recovery link state cleared. '
          'Stopping readiness check.',
        );

        timer.cancel();

        return;
      }

      if (_resetPasswordScreenShown) {
        debugPrint(
          '[RESET PASSWORD] '
          'Reset screen already shown. '
          'Stopping readiness check.',
        );

        timer.cancel();

        return;
      }

      _passwordRecoveryAttempt++;

      final Session? session = _supabase.auth.currentSession;

      final bool validSession = session != null && !session.isExpired;

      debugPrint(
        '[RESET PASSWORD] '
        'Readiness attempt '
        '$_passwordRecoveryAttempt/'
        '$_maxPasswordRecoveryAttempts. '
        'Session valid: $validSession. '
        'Authorized: '
        '$_passwordRecoveryAuthorized.',
      );

      // Preferred path:
      // Supabase already emitted passwordRecovery.
      if (_passwordRecoveryAuthorized && validSession) {
        debugPrint(
          '[RESET PASSWORD] '
          'Recovery ready during retry.',
        );

        timer.cancel();

        _tryOpenResetPasswordScreen();

        return;
      }

      // -------------------------------------------------------
      // ANDROID RESUME FALLBACK
      // -------------------------------------------------------
      //
      // In some resume flows, Supabase may finish establishing
      // the recovery session before the passwordRecovery event
      // is observed by this widget.
      //
      // We only allow this fallback because:
      //
      // 1. The explicit /reset-password deep link was received.
      // 2. A valid Supabase session exists.
      // 3. We are not processing a Provider Invitation.
      //
      // A short delay is used first to give passwordRecovery
      // event priority.

      if (_passwordRecoveryAttempt >= 4 &&
          validSession &&
          _passwordRecoveryAuthorized &&
          !_providerInvitationPending) {
        debugPrint(
          '[RESET PASSWORD] '
          'Verified recovery session available after '
          'deep link. Applying resume retry.',
        );

        _passwordRecoveryAuthorized = true;

        timer.cancel();

        _tryOpenResetPasswordScreen();

        return;
      }

      if (_passwordRecoveryAttempt >= _maxPasswordRecoveryAttempts) {
        debugPrint(
          '[RESET PASSWORD] '
          'Recovery readiness check timed out.',
        );

        timer.cancel();
      }
    });
  }

  // =============================================================
  // TRY OPEN RESET PASSWORD SCREEN
  // =============================================================

  void _tryOpenResetPasswordScreen() {
    if (!mounted) return;

    debugPrint(
      '[RESET PASSWORD] '
      'Checking recovery readiness.',
    );

    // -----------------------------------------------------------
    // REQUIRE CORRECT DEEP LINK
    // -----------------------------------------------------------

    if (!_passwordRecoveryLinkReceived) {
      debugPrint(
        '[RESET PASSWORD] '
        'Waiting for recovery deep link.',
      );

      return;
    }

    // -----------------------------------------------------------
    // REQUIRE AUTHORIZATION
    // -----------------------------------------------------------

    if (!_passwordRecoveryAuthorized) {
      debugPrint(
        '[RESET PASSWORD] '
        'Waiting for recovery authorization.',
      );

      return;
    }

    // -----------------------------------------------------------
    // PROVIDER INVITATION MUST REMAIN INDEPENDENT
    // -----------------------------------------------------------

    if (_providerInvitationPending) {
      debugPrint(
        '[RESET PASSWORD] '
        'Provider Invitation is active.',
      );

      return;
    }

    // -----------------------------------------------------------
    // REQUIRE VALID SESSION
    // -----------------------------------------------------------

    final Session? session = _supabase.auth.currentSession;

    if (session == null || session.isExpired) {
      debugPrint(
        '[RESET PASSWORD] '
        'Valid recovery session unavailable.',
      );

      return;
    }

    _showResetPasswordScreen();
  }

  // =============================================================
  // SHOW RESET PASSWORD SCREEN
  // =============================================================

  void _showResetPasswordScreen() {
    if (!mounted) return;

    if (_resetPasswordScreenShown) {
      debugPrint(
        '[RESET PASSWORD] '
        'Screen already shown.',
      );

      return;
    }

    if (!_passwordRecoveryLinkReceived || !_passwordRecoveryAuthorized) {
      debugPrint(
        '[RESET PASSWORD] '
        'Recovery requirements are not ready.',
      );

      return;
    }

    if (_providerInvitationPending) {
      debugPrint(
        '[RESET PASSWORD] '
        'Provider Invitation is active.',
      );

      return;
    }

    final Session? session = _supabase.auth.currentSession;

    if (session == null || session.isExpired) {
      debugPrint(
        '[RESET PASSWORD] '
        'Valid recovery session unavailable.',
      );

      return;
    }

    _resetPasswordScreenShown = true;

    _passwordRecoveryTimer?.cancel();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      // Re-check before navigation.
      if (!_passwordRecoveryLinkReceived ||
          !_passwordRecoveryAuthorized ||
          _providerInvitationPending) {
        debugPrint(
          '[RESET PASSWORD] '
          'Recovery state changed before navigation.',
        );

        _resetPasswordScreenShown = false;

        return;
      }

      final Session? currentSession = _supabase.auth.currentSession;

      if (currentSession == null || currentSession.isExpired) {
        debugPrint(
          '[RESET PASSWORD] '
          'Recovery session unavailable '
          'before navigation.',
        );

        _resetPasswordScreenShown = false;

        return;
      }

      final NavigatorState? navigator = _navigatorKey.currentState;

      if (navigator == null) {
        debugPrint(
          '[RESET PASSWORD] '
          'Navigator not ready. Retrying.',
        );

        _resetPasswordScreenShown = false;

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _tryOpenResetPasswordScreen();
          }
        });

        return;
      }

      debugPrint(
        '[RESET PASSWORD] '
        'Opening Reset Password screen.',
      );

      navigator.pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (context) => const ResetPasswordScreen(),
        ),
        (route) => false,
      );
    });
  }

  // =============================================================
  // CLEAR PASSWORD RECOVERY STATE
  // =============================================================

  void _clearPasswordRecoveryState() {
    debugPrint(
      '[RESET PASSWORD] '
      'Clearing recovery state.',
    );

    _passwordRecoveryTimer?.cancel();

    _passwordRecoveryTimer = null;

    _passwordRecoveryAttempt = 0;

    _passwordRecoveryLinkReceived = false;

    _passwordRecoveryAuthorized = false;

    _resetPasswordScreenShown = false;
  }

  // =============================================================
  // HANDLE PROVIDER INVITATION
  // =============================================================

  void _handleProviderInvitation(Uri uri) {
    debugPrint(
      '[PROVIDER INVITATION] '
      'Callback received (no tokens logged).',
    );

    // Provider Invitation and normal password recovery must remain
    // independent.
    _passwordRecoveryTimer?.cancel();

    _providerInvitationPending = true;

    _providerPasswordSetupCompleted = false;

    _invitationSessionTimer?.cancel();

    final int attempt = ++_invitationAttempt;

    _invitationSessionTimer = Timer(_invitationWait, () {
      if (!mounted ||
          attempt != _invitationAttempt ||
          !_providerInvitationPending ||
          _providerSetPasswordScreenShown) {
        return;
      }

      if (_supabase.auth.currentSession == null) {
        debugPrint(
          '[PROVIDER INVITATION] '
          'No session after waiting.',
        );

        _providerInvitationPending = false;

        _showInvitationMessage(
          'Invitation authentication did not complete. '
          'Please open a fresh invitation link on this '
          'Android device.',
        );
      } else {
        debugPrint(
          '[PROVIDER INVITATION] '
          'Checking session after wait.',
        );

        unawaited(_checkProviderInvitationAccount());
      }
    });

    if (_supabase.auth.currentSession != null) {
      debugPrint(
        '[PROVIDER INVITATION] '
        'Session present; verifying role.',
      );

      unawaited(_checkProviderInvitationAccount());
    } else {
      debugPrint(
        '[PROVIDER INVITATION] '
        'Waiting for Supabase auth session.',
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

      final BuildContext? context = _navigatorKey.currentContext;

      if (context == null) {
        debugPrint(
          '[PROVIDER INVITATION] '
          'Message could not be displayed.',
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

    debugPrint(
      '[PROVIDER INVITATION] '
      'Checking account.',
    );

    try {
      final User? user = _supabase.auth.currentUser;

      final Session? session = _supabase.auth.currentSession;

      if (user == null || session == null) {
        debugPrint(
          '[PROVIDER INVITATION] '
          'No authenticated user.',
        );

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

      // Prevent stale asynchronous checks from routing another
      // authenticated user.
      if (_supabase.auth.currentUser?.id != userId ||
          _supabase.auth.currentSession == null) {
        debugPrint(
          '[PROVIDER INVITATION] '
          'Session changed during check.',
        );

        return;
      }

      if (account == null) {
        debugPrint(
          '[PROVIDER INVITATION] '
          'Account not found.',
        );

        return;
      }

      final String role =
          account['role']?.toString().trim().toLowerCase() ?? '';

      final String status =
          account['status']?.toString().trim().toLowerCase() ?? '';

      debugPrint(
        '[PROVIDER INVITATION] '
        'Account role: $role',
      );

      debugPrint(
        '[PROVIDER INVITATION] '
        'Account status: $status',
      );

      // ---------------------------------------------------------
      // VALIDATE PROVIDER ROLE
      // ---------------------------------------------------------

      if (role != 'confinement_provider') {
        debugPrint(
          '[PROVIDER INVITATION] '
          'Rejected: not a Provider.',
        );

        _providerInvitationPending = false;

        return;
      }

      // ---------------------------------------------------------
      // VALIDATE ACCOUNT STATUS
      // ---------------------------------------------------------

      if (status != 'pending') {
        debugPrint(
          '[PROVIDER INVITATION] '
          'Rejected: account not pending.',
        );

        _providerInvitationPending = false;

        return;
      }

      // ---------------------------------------------------------
      // OPEN SET PASSWORD SCREEN
      // ---------------------------------------------------------

      debugPrint(
        '[PROVIDER INVITATION] '
        'Provider account validated.',
      );

      _invitationSessionTimer?.cancel();

      _showProviderSetPasswordScreen();
    } on PostgrestException catch (error) {
      debugPrint(
        '[PROVIDER INVITATION] '
        'Database error: '
        '${error.message}',
      );

      _showInvitationMessage(
        'Could not verify Provider account. '
        'Please try again.',
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[PROVIDER INVITATION] '
        'Unexpected error: '
        '${error.runtimeType}',
      );

      _showInvitationMessage(
        'Could not process invitation. '
        'Please try again.',
      );

      debugPrintStack(
        label:
            '[PROVIDER INVITATION] '
            'Stack trace',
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
        '[PROVIDER] '
        'Cannot open Set Password without session.',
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

      debugPrint(
        '[PROVIDER] '
        'Opening Set Password screen.',
      );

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
    debugPrint(
      '[PROVIDER] '
      'Password setup callback received.',
    );

    try {
      _providerPasswordSetupCompleted = true;

      if (_supabase.auth.currentSession != null) {
        await SosPushService.beforeLogout();
        await _supabase.auth.signOut();

        debugPrint(
          '[PROVIDER] '
          'Setup session signed out.',
        );
      }

      _providerInvitationPending = false;

      _providerSetPasswordScreenShown = false;

      _navigateToLogin();
    } on AuthException catch (error) {
      _providerPasswordSetupCompleted = false;

      debugPrint(
        '[PROVIDER] '
        'Sign-out failed: '
        '${error.message}',
      );

      rethrow;
    } catch (error, stackTrace) {
      _providerPasswordSetupCompleted = false;

      debugPrint(
        '[PROVIDER] '
        'Completion error: '
        '${error.runtimeType}',
      );

      debugPrintStack(
        label:
            '[PROVIDER] '
            'Completion stack trace',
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
        debugPrint(
          '[NAVIGATION] '
          'Navigator not ready.',
        );

        return;
      }

      debugPrint(
        '[NAVIGATION] '
        'Opening Login screen.',
      );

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
    _medicationTimer?.cancel();
    debugPrint(
      '[APP] '
      'Disposing application listeners.',
    );

    WidgetsBinding.instance.removeObserver(this);

    _pendingLearnTimer?.cancel();

    _authSubscription.cancel();

    _appLinksSubscription?.cancel();

    _invitationSessionTimer?.cancel();

    _passwordRecoveryTimer?.cancel();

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

      routes: {'/login': (context) => const LoginScreen()},

      home: const LoginScreen(),
    );
  }
}
