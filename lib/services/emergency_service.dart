import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import 'hospital_service.dart';
import 'location_service.dart';

/// Represents the current SOS request status.
enum SosStatus { idle, preparing, simulated, alertSent, failed }

/// Represents the result of an SOS request.
class SosResult {
  final SosStatus status;
  final String message;
  final DateTime triggeredAt;
  final LocationDetails? location;

  /// Indicates whether a real caregiver notification
  /// has been successfully delivered or accepted by
  /// a verified notification provider.
  final bool notificationSent;

  /// Indicates whether the request was only simulated.
  final bool isSimulation;

  const SosResult({
    required this.status,
    required this.message,
    required this.triggeredAt,
    this.location,
    this.notificationSent = false,
    this.isSimulation = false,
  });

  bool get isSuccessful {
    return status == SosStatus.alertSent && notificationSent;
  }

  bool get isSimulated {
    return status == SosStatus.simulated;
  }

  Map<String, dynamic> toJson() {
    return {
      'status': status.name,
      'message': message,
      'triggered_at': triggeredAt.toUtc().toIso8601String(),
      'location': location?.toJson(),
      'notification_sent': notificationSent,
      'is_simulation': isSimulation,
    };
  }
}

/// Represents a temporary hardcoded caregiver.
///
/// This is for UI development only.
/// It must not be used as the destination of a real
/// SOS alert until the caregiver relationship is
/// verified through Supabase.
class EmergencyCaregiver {
  final String name;
  final String relationship;
  final String? phoneNumber;

  const EmergencyCaregiver({
    required this.name,
    required this.relationship,
    this.phoneNumber,
  });

  String get displayName {
    return '$name ($relationship)';
  }
}

/// Exception for emergency-related operations.
class EmergencyServiceException implements Exception {
  final String message;

  const EmergencyServiceException(this.message);

  @override
  String toString() => message;
}

/// Handles MomEase SOS emergency actions.
///
/// Current implementation:
/// - Retrieves GPS location.
/// - Supports simulated SOS alerts.
/// - Finds nearby hospitals.
/// - Opens the phone dialer.
/// - Prevents duplicate SOS operations.
///
/// Future implementation:
/// - Save SOS records to Supabase.
/// - Verify linked caregiver.
/// - Send caregiver notifications.
/// - Confirm notification delivery status.
class EmergencyService {
  static const String malaysiaEmergencyNumber = '999';

  final LocationService _locationService;
  final HospitalService _hospitalService;

  final bool _ownsLocationService;
  final bool _ownsHospitalService;

  bool _isProcessingSos = false;

  /// Simulation mode is enabled by default because
  /// real caregiver notification is not implemented yet.
  final bool simulationMode;

  EmergencyService({
    LocationService? locationService,
    HospitalService? hospitalService,
    this.simulationMode = true,
  }) : _locationService = locationService ?? LocationService(),
       _hospitalService = hospitalService ?? HospitalService(),
       _ownsLocationService = locationService == null,
       _ownsHospitalService = hospitalService == null;

  /// Returns whether an SOS request is in progress.
  bool get isProcessingSos => _isProcessingSos;

  /// Temporary caregiver information for UI testing.
  ///
  /// Replace this with verified Supabase relationship
  /// data before implementing real notifications.
  EmergencyCaregiver get demoCaregiver {
    return const EmergencyCaregiver(name: 'David Tan', relationship: 'Husband');
  }

  /// Triggers the SOS process.
  ///
  /// IMPORTANT:
  /// This implementation does not send a real
  /// emergency notification.
  ///
  /// In simulation mode, it retrieves location and
  /// returns a simulated SOS result.
  ///
  /// When simulationMode is false, it refuses to
  /// claim success because the backend notification
  /// integration has not been implemented yet.
  Future<SosResult> triggerSos() async {
    if (_isProcessingSos) {
      debugPrint('[EmergencyService] Duplicate SOS request blocked');

      throw const EmergencyServiceException(
        'An SOS request is already in progress.',
      );
    }

    _isProcessingSos = true;

    final triggeredAt = DateTime.now();

    debugPrint('[EmergencyService] SOS request started');

    try {
      LocationDetails? location;

      try {
        location = await _locationService.getCurrentLocation();

        debugPrint('[EmergencyService] SOS location acquired');
      } on LocationServiceException catch (error) {
        debugPrint(
          '[EmergencyService] Location unavailable: '
          '${error.message}',
        );
      } catch (error) {
        debugPrint('[EmergencyService] Unexpected location error: $error');
      }

      if (simulationMode) {
        debugPrint('[EmergencyService] SOS simulation completed');

        return SosResult(
          status: SosStatus.simulated,
          message: location != null
              ? 'SOS simulation completed. '
                    'Your location was retrieved successfully. '
                    'No real emergency alert was sent.'
              : 'SOS simulation completed without GPS location. '
                    'No real emergency alert was sent.',
          triggeredAt: triggeredAt,
          location: location,
          notificationSent: false,
          isSimulation: true,
        );
      }

      debugPrint('[EmergencyService] Real SOS backend not configured');

      return SosResult(
        status: SosStatus.failed,
        message:
            'SOS notifications are not configured yet. '
            'Please call emergency services directly if '
            'you need immediate assistance.',
        triggeredAt: triggeredAt,
        location: location,
        notificationSent: false,
        isSimulation: false,
      );
    } catch (error) {
      debugPrint('[EmergencyService] SOS request failed: $error');

      return SosResult(
        status: SosStatus.failed,
        message:
            'Unable to complete the SOS request. '
            'Please call emergency services directly '
            'if you need immediate assistance.',
        triggeredAt: triggeredAt,
        notificationSent: false,
        isSimulation: simulationMode,
      );
    } finally {
      _isProcessingSos = false;

      debugPrint('[EmergencyService] SOS request finished');
    }
  }

  /// Retrieves the current GPS location.
  Future<LocationDetails> getCurrentLocation() async {
    debugPrint('[EmergencyService] Requesting current location');

    return _locationService.getCurrentLocation();
  }

  /// Refreshes the current GPS location.
  Future<LocationDetails> refreshLocation() async {
    debugPrint('[EmergencyService] Refreshing location');

    return _locationService.refreshLocation();
  }

  /// Finds nearby hospitals.
  Future<HospitalSearchResult> findNearbyHospitals({
    required double latitude,
    required double longitude,
    bool forceRefresh = false,
  }) async {
    debugPrint('[EmergencyService] Searching nearby hospitals');

    return _hospitalService.findNearbyHospitals(
      latitude: latitude,
      longitude: longitude,
      forceRefresh: forceRefresh,
    );
  }

  /// Finds the recommended nearby hospital.
  Future<NearbyHospital?> findRecommendedHospital({
    required double latitude,
    required double longitude,
    bool forceRefresh = false,
  }) async {
    debugPrint('[EmergencyService] Finding recommended hospital');

    return _hospitalService.findRecommendedHospital(
      latitude: latitude,
      longitude: longitude,
      forceRefresh: forceRefresh,
    );
  }

  /// Opens the phone dialer for the selected hospital.
  ///
  /// The user must confirm the call in the phone app.
  Future<bool> callHospital(NearbyHospital hospital) async {
    debugPrint('[EmergencyService] Opening hospital dialer');

    return _hospitalService.openHospitalDialer(hospital);
  }

  /// Opens the phone dialer for Malaysia emergency services.
  ///
  /// This does not automatically place a call.
  ///
  /// The phone application is opened with 999
  /// prefilled so the user can confirm the call.
  Future<bool> callEmergencyServices() async {
    debugPrint('[EmergencyService] Opening emergency dialer');

    final uri = Uri(scheme: 'tel', path: malaysiaEmergencyNumber);

    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched) {
        throw const EmergencyServiceException(
          'Unable to open the emergency phone dialer.',
        );
      }

      debugPrint('[EmergencyService] Emergency dialer opened');

      return true;
    } on EmergencyServiceException {
      rethrow;
    } catch (error) {
      debugPrint('[EmergencyService] Emergency dialer error: $error');

      throw const EmergencyServiceException(
        'Unable to open the phone dialer. '
        'Please dial 999 manually.',
      );
    }
  }

  /// Opens the dialer for a supplied phone number.
  ///
  /// Useful for verified caregiver phone numbers
  /// in a future implementation.
  Future<bool> callPhoneNumber(String phoneNumber) async {
    debugPrint('[EmergencyService] Opening phone dialer');

    return _hospitalService.openPhoneDialer(phoneNumber);
  }

  /// Returns an OpenStreetMap link for a location.
  String getLocationMapUrl(LocationDetails location) {
    return location.openStreetMapUrl;
  }

  /// Returns a formatted location message for a future
  /// verified caregiver notification.
  ///
  /// Calling this method does not send any message.
  String buildSosMessage(LocationDetails location) {
    debugPrint('[EmergencyService] Building SOS location message');

    return location.sosLocationMessage;
  }

  /// Releases resources owned by this service.
  void dispose() {
    debugPrint('[EmergencyService] Disposing service resources');

    if (_ownsLocationService) {
      _locationService.dispose();
    }

    if (_ownsHospitalService) {
      _hospitalService.dispose();
    }
  }
}
