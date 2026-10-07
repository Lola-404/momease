import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PartnershipService {
  PartnershipService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const Duration _timeout = Duration(seconds: 20);

  Future<int> submitApplication({
    required String centreName,
    required String centreAddress,
    required String contactPerson,
    required String contactEmail,
    required String contactNumber,
  }) async {
    debugPrint(
      '[PartnershipService] Submitting partnership application...',
    );

    try {
      final dynamic result = await _client
          .rpc(
            'submit_partnership_application',
            params: <String, dynamic>{
              'p_centre_name': centreName.trim(),
              'p_centre_address': centreAddress.trim(),
              'p_contact_person': contactPerson.trim(),
              'p_contact_email': contactEmail.trim().toLowerCase(),
              'p_contact_number': contactNumber.trim(),
            },
          )
          .timeout(_timeout);

      final int? applicationId = _parseApplicationId(result);

      if (applicationId == null) {
        throw const FormatException(
          'Invalid application ID returned by Supabase.',
        );
      }

      debugPrint(
        '[PartnershipService] Application submitted successfully. '
        'Application ID: $applicationId',
      );

      return applicationId;
    } on TimeoutException catch (error, stackTrace) {
      debugPrint(
        '[PartnershipService] Submission timed out: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    } on PostgrestException catch (error, stackTrace) {
      debugPrint(
        '[PartnershipService] Supabase error: ${error.message}',
      );
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    } catch (error, stackTrace) {
      debugPrint(
        '[PartnershipService] Unexpected error: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  int? _parseApplicationId(dynamic result) {
    if (result is int) {
      return result;
    }

    if (result is num) {
      return result.toInt();
    }

    if (result is String) {
      return int.tryParse(result);
    }

    return null;
  }
}