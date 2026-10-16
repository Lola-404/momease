import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// ============================================================
// PREMIUM SERVICE
// ============================================================

class PremiumService {
  PremiumService._();

  static final PremiumService instance = PremiumService._();

  final SupabaseClient _supabase = Supabase.instance.client;

  static const Duration _requestTimeout = Duration(seconds: 30);

  // ============================================================
  // PENDING PAYPAL ORDER
  //
  // Keeps the currently created PayPal order available while
  // the user leaves MomEase and completes approval in the
  // external PayPal browser.
  //
  // IMPORTANT:
  // This is only temporary client-side routing state.
  // The backend still remains responsible for securely
  // validating and capturing the PayPal payment.
  // ============================================================

  PayPalOrderResult? _pendingPayPalOrder;

  PayPalOrderResult? get pendingPayPalOrder => _pendingPayPalOrder;

  bool get hasPendingPayPalOrder => _pendingPayPalOrder != null;

  // ============================================================
  // CURRENT PREMIUM PACKAGE
  // ============================================================

  Future<PremiumPackage> getPremiumPackage() async {
    debugPrint(
      '[PREMIUM] Loading MomEase Full Access package.',
    );

    try {
      final Map<String, dynamic> data = await _supabase
          .from('pregnancy_care_packages')
          .select(
            'package_id, package_name, description, price, status',
          )
          .eq(
            'package_name',
            'MomEase Full Access',
          )
          .eq(
            'status',
            'active',
          )
          .single()
          .timeout(_requestTimeout);

      final PremiumPackage package =
          PremiumPackage.fromJson(data);

      debugPrint(
        '[PREMIUM] Package loaded successfully. '
        'Package ID: ${package.packageId}, '
        'Price: MYR ${package.price.toStringAsFixed(2)}',
      );

      return package;
    } on TimeoutException {
      debugPrint(
        '[PREMIUM] Package request timed out.',
      );

      rethrow;
    } catch (error, stackTrace) {
      debugPrint(
        '[PREMIUM] Failed to load Premium package: $error',
      );

      debugPrintStack(
        label:
            '[PREMIUM] Package loading stack trace',
        stackTrace: stackTrace,
      );

      rethrow;
    }
  }

  // ============================================================
  // PREMIUM STATUS
  // ============================================================

  Future<bool> isPremiumActive() async {
    debugPrint(
      '[PREMIUM] Checking current Premium status.',
    );

    try {
      final User? user = _supabase.auth.currentUser;

      if (user == null) {
        debugPrint(
          '[PREMIUM] Premium check stopped: '
          'no authenticated user.',
        );

        return false;
      }

      final Map<String, dynamic>? profile =
          await _supabase
              .from('pregnancy_profiles')
              .select(
                'pregnancy_profile_id',
              )
              .eq(
                'user_id',
                user.id,
              )
              .maybeSingle()
              .timeout(_requestTimeout);

      if (profile == null) {
        debugPrint(
          '[PREMIUM] Premium check: '
          'pregnancy profile not found.',
        );

        return false;
      }

      final dynamic subscription =
          await _supabase
              .from('package_subscriptions')
              .select(
                '''
                subscription_id,
                status,
                package_id,
                pregnancy_care_packages!inner (
                  package_name
                )
                ''',
              )
              .eq(
                'pregnancy_profile_id',
                profile['pregnancy_profile_id'],
              )
              .eq(
                'status',
                'active',
              )
              .eq(
                'pregnancy_care_packages.package_name',
                'MomEase Full Access',
              )
              .maybeSingle()
              .timeout(_requestTimeout);

      final bool active = subscription != null;

      debugPrint(
        active
            ? '[PREMIUM] MomEase Full Access is ACTIVE.'
            : '[PREMIUM] MomEase Full Access is NOT active.',
      );

      return active;
    } on TimeoutException {
      debugPrint(
        '[PREMIUM] Premium status check timed out.',
      );

      rethrow;
    } catch (error, stackTrace) {
      debugPrint(
        '[PREMIUM] Premium status check failed: $error',
      );

      debugPrintStack(
        label:
            '[PREMIUM] Status check stack trace',
        stackTrace: stackTrace,
      );

      rethrow;
    }
  }

  // ============================================================
  // CREATE PAYPAL ORDER
  // ============================================================

  Future<PayPalOrderResult> createPayPalOrder() async {
    debugPrint(
      '[PREMIUM] Starting PayPal order creation.',
    );

    try {
      final Session? session =
          _supabase.auth.currentSession;

      if (session == null || session.isExpired) {
        throw const PremiumException(
          'Your login session has expired. '
          'Please log in again.',
        );
      }

      // --------------------------------------------------------
      // SAFETY CHECK
      //
      // Never create another Premium purchase when the user
      // already owns the package.
      // --------------------------------------------------------

      final bool alreadyPremium =
          await isPremiumActive();

      if (alreadyPremium) {
        throw const PremiumException(
          'MomEase Premium is already active '
          'for your account.',
        );
      }

      debugPrint(
        '[PREMIUM] Calling paypal-create-order '
        'Edge Function.',
      );

      final FunctionResponse response =
          await _supabase.functions
              .invoke(
                'paypal-create-order',
                headers: {
                  'Authorization':
                      'Bearer ${session.accessToken}',
                },
                body: <String, dynamic>{},
              )
              .timeout(_requestTimeout);

      debugPrint(
        '[PREMIUM] paypal-create-order returned '
        'HTTP ${response.status}.',
      );

      final Map<String, dynamic> data =
          _asStringDynamicMap(
        response.data,
      );

      if (response.status < 200 ||
          response.status >= 300) {
        throw PremiumException(
          _messageFromResponse(
            data,
            fallback:
                'Unable to start PayPal payment.',
          ),
        );
      }

      if (data['success'] != true) {
        throw PremiumException(
          _messageFromResponse(
            data,
            fallback:
                'PayPal payment could not be started.',
          ),
        );
      }

      final PayPalOrderResult result =
          PayPalOrderResult.fromJson(data);

      if (result.orderId.isEmpty ||
          result.subscriptionId <= 0 ||
          result.approvalUrl.isEmpty) {
        throw const PremiumException(
          'PayPal returned incomplete '
          'payment information.',
        );
      }

      final Uri? approvalUri =
          Uri.tryParse(result.approvalUrl);

      if (approvalUri == null ||
          approvalUri.scheme != 'https' ||
          approvalUri.host.isEmpty) {
        throw const PremiumException(
          'PayPal returned an invalid checkout link.',
        );
      }

      // --------------------------------------------------------
      // SAVE CURRENT PAYPAL ORDER
      //
      // main.dart will use this after the PayPal browser
      // redirects back to MomEase.
      // --------------------------------------------------------

      _pendingPayPalOrder = result;

      debugPrint(
        '[PREMIUM] PayPal order created successfully. '
        'Order ID: ${result.orderId}, '
        'Subscription ID: ${result.subscriptionId}',
      );

      debugPrint(
        '[PREMIUM] Pending PayPal order saved '
        'for callback handling.',
      );

      return result;
    } on TimeoutException {
      debugPrint(
        '[PREMIUM] PayPal order creation timed out.',
      );

      throw const PremiumException(
        'PayPal is taking too long to respond. '
        'Please try again.',
      );
    } on PremiumException {
      rethrow;
    } on FunctionException catch (error) {
      debugPrint(
        '[PREMIUM] paypal-create-order '
        'Edge Function error: $error',
      );

      throw const PremiumException(
        'Unable to start PayPal payment. '
        'Please try again.',
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[PREMIUM] Unexpected PayPal '
        'order creation error: $error',
      );

      debugPrintStack(
        label:
            '[PREMIUM] Create order stack trace',
        stackTrace: stackTrace,
      );

      throw const PremiumException(
        'Unable to start PayPal payment. '
        'Please try again.',
      );
    }
  }

  // ============================================================
  // FIND PENDING PAYPAL ORDER
  // ============================================================

  PayPalOrderResult? getPendingPayPalOrder(
    String orderId,
  ) {
    final String normalizedOrderId =
        orderId.trim();

    if (normalizedOrderId.isEmpty) {
      debugPrint(
        '[PREMIUM] Pending order lookup rejected: '
        'empty PayPal Order ID.',
      );

      return null;
    }

    final PayPalOrderResult? pending =
        _pendingPayPalOrder;

    if (pending == null) {
      debugPrint(
        '[PREMIUM] No pending PayPal order '
        'is currently stored.',
      );

      return null;
    }

    if (pending.orderId != normalizedOrderId) {
      debugPrint(
        '[PREMIUM] PayPal callback Order ID '
        'does not match the pending order.',
      );

      return null;
    }

    debugPrint(
      '[PREMIUM] Pending PayPal order matched '
      'successfully. '
      'Subscription ID: ${pending.subscriptionId}',
    );

    return pending;
  }

  // ============================================================
  // CLEAR PENDING PAYPAL ORDER
  // ============================================================

  void clearPendingPayPalOrder({
    String? orderId,
  }) {
    final PayPalOrderResult? pending =
        _pendingPayPalOrder;

    if (pending == null) {
      return;
    }

    // If an order ID is supplied, only clear the matching order.
    if (orderId != null &&
        orderId.trim().isNotEmpty &&
        pending.orderId != orderId.trim()) {
      debugPrint(
        '[PREMIUM] Pending PayPal order was not cleared '
        'because the Order ID did not match.',
      );

      return;
    }

    debugPrint(
      '[PREMIUM] Clearing pending PayPal order. '
      'Order ID: ${pending.orderId}',
    );

    _pendingPayPalOrder = null;
  }

  // ============================================================
  // CAPTURE PENDING PAYPAL ORDER
  //
  // Convenience method used by main.dart after:
  //
  // io.momease.app://paypal-success?orderId=...
  //
  // It safely resolves the subscription ID from the order
  // that MomEase created before opening PayPal.
  // ============================================================

  Future<PremiumPaymentResult>
      capturePendingPayPalOrder({
    required String orderId,
  }) async {
    final String normalizedOrderId =
        orderId.trim();

    debugPrint(
      '[PREMIUM] Resolving pending PayPal order '
      'for secure capture.',
    );

    final PayPalOrderResult? pending =
        getPendingPayPalOrder(
      normalizedOrderId,
    );

    if (pending == null) {
      throw const PremiumException(
        'MomEase could not match this PayPal payment '
        'to the pending Premium purchase. '
        'Please check your Premium status before '
        'trying again.',
      );
    }

    final PremiumPaymentResult result =
        await capturePayPalOrder(
      orderId: normalizedOrderId,
      subscriptionId: pending.subscriptionId,
    );

    if (result.premiumActive) {
      clearPendingPayPalOrder(
        orderId: normalizedOrderId,
      );
    }

    return result;
  }

  // ============================================================
  // CAPTURE PAYPAL ORDER
  // ============================================================

  Future<PremiumPaymentResult> capturePayPalOrder({
    required String orderId,
    required int subscriptionId,
  }) async {
    final String normalizedOrderId =
        orderId.trim();

    if (normalizedOrderId.isEmpty) {
      throw const PremiumException(
        'PayPal Order ID is missing.',
      );
    }

    if (subscriptionId <= 0) {
      throw const PremiumException(
        'Premium subscription information '
        'is invalid.',
      );
    }

    debugPrint(
      '[PREMIUM] Starting PayPal capture. '
      'Order ID: $normalizedOrderId, '
      'Subscription ID: $subscriptionId',
    );

    try {
      final Session? session =
          _supabase.auth.currentSession;

      if (session == null || session.isExpired) {
        throw const PremiumException(
          'Your login session has expired. '
          'Please log in again.',
        );
      }

      final FunctionResponse response =
          await _supabase.functions
              .invoke(
                'paypal-capture-order',
                headers: {
                  'Authorization':
                      'Bearer ${session.accessToken}',
                },
                body: <String, dynamic>{
                  'orderId': normalizedOrderId,
                  'subscriptionId':
                      subscriptionId,
                },
              )
              .timeout(_requestTimeout);

      debugPrint(
        '[PREMIUM] paypal-capture-order returned '
        'HTTP ${response.status}.',
      );

      final Map<String, dynamic> data =
          _asStringDynamicMap(
        response.data,
      );

      if (response.status < 200 ||
          response.status >= 300) {
        throw PremiumException(
          _messageFromResponse(
            data,
            fallback:
                'Unable to complete PayPal payment.',
          ),
        );
      }

      if (data['success'] != true ||
          data['premiumActive'] != true) {
        throw PremiumException(
          _messageFromResponse(
            data,
            fallback:
                'Payment could not be confirmed '
                'by MomEase.',
          ),
        );
      }

      final PremiumPaymentResult result =
          PremiumPaymentResult.fromJson(data);

      if (!result.premiumActive) {
        throw const PremiumException(
          'Payment was received, but Premium '
          'activation could not be confirmed.',
        );
      }

      // --------------------------------------------------------
      // EXTRA VERIFICATION
      //
      // If the backend returns an order/subscription ID,
      // make sure it corresponds to the payment MomEase
      // requested.
      // --------------------------------------------------------

      if (result.orderId.isNotEmpty &&
          result.orderId != normalizedOrderId) {
        throw const PremiumException(
          'MomEase received a mismatched '
          'PayPal payment confirmation.',
        );
      }

      if (result.subscriptionId > 0 &&
          result.subscriptionId !=
              subscriptionId) {
        throw const PremiumException(
          'MomEase received a mismatched '
          'Premium subscription confirmation.',
        );
      }

      debugPrint(
        '[PREMIUM] Payment confirmed successfully. '
        'Payment ID: ${result.paymentId}, '
        'Premium Active: ${result.premiumActive}, '
        'Already Completed: '
        '${result.alreadyCompleted}',
      );

      // --------------------------------------------------------
      // FINAL DATABASE STATUS CHECK
      //
      // Do not rely only on the Edge Function response.
      // Confirm that the active subscription can now be read
      // from Supabase.
      // --------------------------------------------------------

      final bool active =
          await isPremiumActive();

      if (!active) {
        debugPrint(
          '[PREMIUM] Capture returned success but '
          'active Premium subscription was not found.',
        );

        throw const PremiumException(
          'Payment was confirmed, but Premium '
          'activation is still being processed. '
          'Please check your Premium status again.',
        );
      }

      debugPrint(
        '[PREMIUM] Supabase confirms '
        'MomEase Premium is ACTIVE.',
      );

      return result;
    } on TimeoutException {
      debugPrint(
        '[PREMIUM] PayPal capture timed out.',
      );

      throw const PremiumException(
        'Payment confirmation is taking too long. '
        'Please check your Premium status '
        'before trying again.',
      );
    } on PremiumException {
      rethrow;
    } on FunctionException catch (error) {
      debugPrint(
        '[PREMIUM] paypal-capture-order '
        'Edge Function error: $error',
      );

      throw const PremiumException(
        'Unable to confirm PayPal payment. '
        'Please try again.',
      );
    } catch (error, stackTrace) {
      debugPrint(
        '[PREMIUM] Unexpected PayPal '
        'capture error: $error',
      );

      debugPrintStack(
        label:
            '[PREMIUM] Capture stack trace',
        stackTrace: stackTrace,
      );

      throw const PremiumException(
        'Unable to confirm PayPal payment. '
        'Please try again.',
      );
    }
  }

  // ============================================================
  // RESET PAYMENT STATE
  //
  // Use this on PayPal cancellation or logout.
  // ============================================================

  void resetPendingPayment() {
    debugPrint(
      '[PREMIUM] Resetting pending '
      'PayPal payment state.',
    );

    _pendingPayPalOrder = null;
  }

  // ============================================================
  // HELPERS
  // ============================================================

  static Map<String, dynamic> _asStringDynamicMap(
    dynamic value,
  ) {
    if (value is Map<String, dynamic>) {
      return value;
    }

    if (value is Map) {
      return value.map(
        (dynamic key, dynamic value) =>
            MapEntry(
          key.toString(),
          value,
        ),
      );
    }

    return <String, dynamic>{};
  }

  static String _messageFromResponse(
    Map<String, dynamic> data, {
    required String fallback,
  }) {
    final dynamic message =
        data['message'];

    if (message is String &&
        message.trim().isNotEmpty) {
      return message.trim();
    }

    return fallback;
  }
}

// ============================================================
// PREMIUM PACKAGE MODEL
// ============================================================

class PremiumPackage {
  final int packageId;
  final String packageName;
  final String description;
  final double price;
  final String status;

  const PremiumPackage({
    required this.packageId,
    required this.packageName,
    required this.description,
    required this.price,
    required this.status,
  });

  factory PremiumPackage.fromJson(
    Map<String, dynamic> json,
  ) {
    return PremiumPackage(
      packageId:
          _toInt(json['package_id']),
      packageName:
          json['package_name']?.toString() ?? '',
      description:
          json['description']?.toString() ?? '',
      price:
          _toDouble(json['price']),
      status:
          json['status']?.toString() ?? '',
    );
  }
}

// ============================================================
// PAYPAL ORDER RESULT
// ============================================================

class PayPalOrderResult {
  final String orderId;
  final int subscriptionId;
  final int packageId;
  final String packageName;
  final String currency;
  final double amount;
  final String approvalUrl;

  const PayPalOrderResult({
    required this.orderId,
    required this.subscriptionId,
    required this.packageId,
    required this.packageName,
    required this.currency,
    required this.amount,
    required this.approvalUrl,
  });

  factory PayPalOrderResult.fromJson(
    Map<String, dynamic> json,
  ) {
    return PayPalOrderResult(
      orderId:
          json['orderId']?.toString() ?? '',
      subscriptionId:
          _toInt(json['subscriptionId']),
      packageId:
          _toInt(json['packageId']),
      packageName:
          json['packageName']?.toString() ?? '',
      currency:
          json['currency']?.toString() ?? '',
      amount:
          _toDouble(json['amount']),
      approvalUrl:
          json['approvalUrl']?.toString() ?? '',
    );
  }
}

// ============================================================
// PAYMENT RESULT
// ============================================================

class PremiumPaymentResult {
  final String orderId;
  final String captureId;
  final int paymentId;
  final int subscriptionId;
  final String packageName;
  final double amount;
  final String currency;
  final bool premiumActive;
  final String? activatedAt;
  final bool alreadyCompleted;

  const PremiumPaymentResult({
    required this.orderId,
    required this.captureId,
    required this.paymentId,
    required this.subscriptionId,
    required this.packageName,
    required this.amount,
    required this.currency,
    required this.premiumActive,
    required this.activatedAt,
    required this.alreadyCompleted,
  });

  factory PremiumPaymentResult.fromJson(
    Map<String, dynamic> json,
  ) {
    return PremiumPaymentResult(
      orderId:
          json['orderId']?.toString() ?? '',
      captureId:
          json['captureId']?.toString() ?? '',
      paymentId:
          _toInt(json['paymentId']),
      subscriptionId:
          _toInt(json['subscriptionId']),
      packageName:
          json['packageName']?.toString() ??
              'MomEase Full Access',
      amount:
          _toDouble(json['amount']),
      currency:
          json['currency']?.toString() ??
              'MYR',
      premiumActive:
          json['premiumActive'] == true,
      activatedAt:
          json['activatedAt']?.toString(),
      alreadyCompleted:
          json['alreadyCompleted'] == true,
    );
  }
}

// ============================================================
// PREMIUM EXCEPTION
// ============================================================

class PremiumException implements Exception {
  final String message;

  const PremiumException(
    this.message,
  );

  @override
  String toString() => message;
}

// ============================================================
// PARSING HELPERS
// ============================================================

int _toInt(
  dynamic value,
) {
  if (value is int) {
    return value;
  }

  return int.tryParse(
        value?.toString() ?? '',
      ) ??
      0;
}

double _toDouble(
  dynamic value,
) {
  if (value is double) {
    return value;
  }

  if (value is num) {
    return value.toDouble();
  }

  return double.tryParse(
        value?.toString() ?? '',
      ) ??
      0;
}