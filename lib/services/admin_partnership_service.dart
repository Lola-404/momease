import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminPartnershipService {
  AdminPartnershipService({SupabaseClient? supabase})
      : _supabase = supabase ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  static const Duration _requestTimeout = Duration(seconds: 20);

  static const String _reviewFunctionName =
      'review-partnership-application';

  // ============================================================
  // APPROVE PARTNERSHIP APPLICATION
  // ============================================================

  Future<AdminPartnershipReviewResult> approveApplication({
    required int applicationId,
  }) async {
    debugPrint(
      '[AdminPartnershipService] Starting approval request '
      'for application $applicationId.',
    );

    if (applicationId <= 0) {
      debugPrint(
        '[AdminPartnershipService] Invalid application ID.',
      );

      throw const AdminPartnershipException(
        'Invalid partnership application.',
      );
    }

    // ----------------------------------------------------------
    // AUTH SESSION CHECK
    // ----------------------------------------------------------

    final Session? session = _supabase.auth.currentSession;
    final User? user = _supabase.auth.currentUser;

    debugPrint(
      '[AdminPartnershipService] '
      'Auth session available: ${session != null}.',
    );

    debugPrint(
      '[AdminPartnershipService] '
      'Authenticated user available: ${user != null}.',
    );

    if (session == null || user == null) {
      debugPrint(
        '[AdminPartnershipService] '
        'Approval stopped because no authenticated session is available.',
      );

      throw const AdminPartnershipException(
        'Your login session is no longer available. '
        'Please sign in again.',
      );
    }

    debugPrint(
      '[AdminPartnershipService] '
      'Authenticated session confirmed before approval request.',
    );

    try {
      final response = await _supabase.functions
          .invoke(
            _reviewFunctionName,
            body: <String, dynamic>{
              'application_id': applicationId,
              'action': 'approve',
            },
          )
          .timeout(_requestTimeout);

      debugPrint(
        '[AdminPartnershipService] Approval response received '
        'for application $applicationId.',
      );

      return _parseReviewResponse(
        response: response,
        applicationId: applicationId,
        requestedAction: 'approve',
      );
    } on TimeoutException {
      debugPrint(
        '[AdminPartnershipService] Approval request timed out '
        'for application $applicationId.',
      );

      throw const AdminPartnershipException(
        'The approval request took too long. Please try again.',
      );
    } on FunctionException catch (error) {
      debugPrint(
        '[AdminPartnershipService] Edge Function error during approval. '
        'Status: ${error.status}',
      );

      throw AdminPartnershipException(
        _messageFromFunctionException(
          error,
          fallback:
              'Unable to approve the partnership application.',
        ),
      );
    } on AdminPartnershipException {
      rethrow;
    } catch (error) {
      debugPrint(
        '[AdminPartnershipService] Unexpected approval error: '
        '${error.runtimeType}',
      );

      throw const AdminPartnershipException(
        'An unexpected error occurred while approving the application.',
      );
    }
  }

  // ============================================================
  // REJECT PARTNERSHIP APPLICATION
  // ============================================================

  Future<AdminPartnershipReviewResult> rejectApplication({
    required int applicationId,
    required String rejectionReason,
  }) async {
    debugPrint(
      '[AdminPartnershipService] Starting rejection request '
      'for application $applicationId.',
    );

    if (applicationId <= 0) {
      debugPrint(
        '[AdminPartnershipService] Invalid application ID.',
      );

      throw const AdminPartnershipException(
        'Invalid partnership application.',
      );
    }

    final String trimmedReason = rejectionReason.trim();

    if (trimmedReason.isEmpty) {
      debugPrint(
        '[AdminPartnershipService] Rejection reason is empty.',
      );

      throw const AdminPartnershipException(
        'Please provide a reason for rejecting the application.',
      );
    }

    // ----------------------------------------------------------
    // AUTH SESSION CHECK
    // ----------------------------------------------------------

    final Session? session = _supabase.auth.currentSession;
    final User? user = _supabase.auth.currentUser;

    debugPrint(
      '[AdminPartnershipService] '
      'Auth session available: ${session != null}.',
    );

    debugPrint(
      '[AdminPartnershipService] '
      'Authenticated user available: ${user != null}.',
    );

    if (session == null || user == null) {
      debugPrint(
        '[AdminPartnershipService] '
        'Rejection stopped because no authenticated session is available.',
      );

      throw const AdminPartnershipException(
        'Your login session is no longer available. '
        'Please sign in again.',
      );
    }

    debugPrint(
      '[AdminPartnershipService] '
      'Authenticated session confirmed before rejection request.',
    );

    try {
      final response = await _supabase.functions
          .invoke(
            _reviewFunctionName,
            body: <String, dynamic>{
              'application_id': applicationId,
              'action': 'reject',
              'rejection_reason': trimmedReason,
            },
          )
          .timeout(_requestTimeout);

      debugPrint(
        '[AdminPartnershipService] Rejection response received '
        'for application $applicationId.',
      );

      return _parseReviewResponse(
        response: response,
        applicationId: applicationId,
        requestedAction: 'reject',
      );
    } on TimeoutException {
      debugPrint(
        '[AdminPartnershipService] Rejection request timed out '
        'for application $applicationId.',
      );

      throw const AdminPartnershipException(
        'The rejection request took too long. Please try again.',
      );
    } on FunctionException catch (error) {
      debugPrint(
        '[AdminPartnershipService] Edge Function error during rejection. '
        'Status: ${error.status}',
      );

      throw AdminPartnershipException(
        _messageFromFunctionException(
          error,
          fallback:
              'Unable to reject the partnership application.',
        ),
      );
    } on AdminPartnershipException {
      rethrow;
    } catch (error) {
      debugPrint(
        '[AdminPartnershipService] Unexpected rejection error: '
        '${error.runtimeType}',
      );

      throw const AdminPartnershipException(
        'An unexpected error occurred while rejecting the application.',
      );
    }
  }

  // ============================================================
  // RESPONSE PARSER
  // ============================================================

  AdminPartnershipReviewResult _parseReviewResponse({
    required FunctionResponse response,
    required int applicationId,
    required String requestedAction,
  }) {
    final dynamic data = response.data;

    if (data is! Map) {
      debugPrint(
        '[AdminPartnershipService] '
        'Invalid Edge Function response format.',
      );

      throw const AdminPartnershipException(
        'The server returned an invalid response.',
      );
    }

    final Map<String, dynamic> responseData =
        Map<String, dynamic>.from(data);

    final bool success = responseData['success'] == true;

    final String? message =
        responseData['message']?.toString().trim();

    final String? action =
        responseData['action']?.toString().trim();

    final int? returnedApplicationId =
        _parseApplicationId(
      responseData['application_id'],
    );

    if (!success) {
      debugPrint(
        '[AdminPartnershipService] '
        'Review request was not successful.',
      );

      throw AdminPartnershipException(
        message == null || message.isEmpty
            ? 'Unable to review the partnership application.'
            : message,
      );
    }

    if (returnedApplicationId != null &&
        returnedApplicationId != applicationId) {
      debugPrint(
        '[AdminPartnershipService] '
        'Application ID mismatch in server response.',
      );

      throw const AdminPartnershipException(
        'The server returned an unexpected application response.',
      );
    }

    debugPrint(
      '[AdminPartnershipService] '
      '$requestedAction request completed successfully '
      'for application $applicationId.',
    );

    return AdminPartnershipReviewResult(
      success: true,
      applicationId:
          returnedApplicationId ?? applicationId,
      action: action ?? requestedAction,
      message: message == null || message.isEmpty
          ? 'Application reviewed successfully.'
          : message,
    );
  }

  // ============================================================
  // FUNCTION ERROR MESSAGE
  // ============================================================

  String _messageFromFunctionException(
    FunctionException error, {
    required String fallback,
  }) {
    final dynamic details = error.details;

    if (details is Map) {
      final Map<String, dynamic> map =
          Map<String, dynamic>.from(details);

      final String? message =
          map['message']?.toString().trim();

      if (message != null && message.isNotEmpty) {
        return message;
      }
    }

    if (details is String &&
        details.trim().isNotEmpty) {
      return details.trim();
    }

    return fallback;
  }

  // ============================================================
  // APPLICATION ID PARSER
  // ============================================================

  int? _parseApplicationId(dynamic value) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    if (value is String) {
      return int.tryParse(value);
    }

    return null;
  }
}

// ============================================================
// REVIEW RESULT
// ============================================================

class AdminPartnershipReviewResult {
  const AdminPartnershipReviewResult({
    required this.success,
    required this.applicationId,
    required this.action,
    required this.message,
  });

  final bool success;
  final int applicationId;
  final String action;
  final String message;

  bool get isRejected => action == 'reject';

  /// At the current backend testing stage, approve returns
  /// "approve_validation".
  ///
  /// After the real provider creation flow is enabled,
  /// the Edge Function will return "approve".
  bool get isApprovalValidation =>
      action == 'approve_validation';

  bool get isApproved => action == 'approve';

  @override
  String toString() {
    return 'AdminPartnershipReviewResult('
        'success: $success, '
        'applicationId: $applicationId, '
        'action: $action'
        ')';
  }
}

// ============================================================
// SERVICE EXCEPTION
// ============================================================

class AdminPartnershipException implements Exception {
  const AdminPartnershipException(this.message);

  final String message;

  @override
  String toString() => message;
}