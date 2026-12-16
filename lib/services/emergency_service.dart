import 'dart:math';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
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
  final String? alertId;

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
    this.alertId,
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
      'alert_id': alertId,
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
  final String? userId;

  const EmergencyCaregiver({
    required this.name,
    required this.relationship,
    this.phoneNumber,
    this.userId,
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
    this.simulationMode = false,
  }) : _locationService = locationService ?? LocationService(),
       _hospitalService = hospitalService ?? HospitalService(),
       _ownsLocationService = locationService == null,
       _ownsHospitalService = hospitalService == null;

  /// Returns whether an SOS request is in progress.
  bool get isProcessingSos => _isProcessingSos;

  Future<List<EmergencyCaregiver>> contacts() async {
    final client = Supabase.instance.client;
    final rows = List<Map<String, dynamic>>.from(await client.rpc('get_sos_caregivers'));
    final order = (client.auth.currentUser?.userMetadata?['caregiver_display_order'] as List?) ?? [];
    int rank(dynamic id) { final i = order.indexOf(id); return i < 0 ? 999 : i; }
    rows.sort((a,b) => rank(a['caregiver_user_id']).compareTo(rank(b['caregiver_user_id'])) != 0 ? rank(a['caregiver_user_id']).compareTo(rank(b['caregiver_user_id'])) : (a['priority_order'] as num).compareTo(b['priority_order'] as num));
    return rows.map((r) => EmergencyCaregiver(userId: r['caregiver_user_id']?.toString(), name: r['full_name']?.toString() ?? 'Caregiver', relationship: r['relationship']?.toString() ?? '', phoneNumber: r['phone_number']?.toString())).toList();
  }
  Future<SosResult> triggerSos({String? address}) async {
    if (_isProcessingSos) throw const EmergencyServiceException('SOS already in progress.');
    _isProcessingSos = true;
    final now = DateTime.now();
    LocationDetails? location;
    try {
      try {
        location = await _locationService.refreshLocation().timeout(const Duration(seconds: 12));
      } catch (error) {
        debugPrint('[SOS] event=gps_unavailable type=${error.runtimeType}');
      }
      final session = Supabase.instance.client.auth.currentSession;
      debugPrint('[SOS] event=submit_start session_present=${session != null} session_expired=${session?.isExpired}');
      final random = Random.secure();
      final bytes = List<int>.generate(16, (_) => random.nextInt(256));
      bytes[6] = (bytes[6] & 15) | 64; bytes[8] = (bytes[8] & 63) | 128;
      final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      final requestId = '${hex.substring(0,8)}-${hex.substring(8,12)}-${hex.substring(12,16)}-${hex.substring(16,20)}-${hex.substring(20)}';
      final response = await Supabase.instance.client.functions.invoke('send-sos', body: {'request_id':requestId,'latitude':location?.latitude,'longitude':location?.longitude,'location':address ?? location?.formattedAddress});
      debugPrint('[SOS] event=submit_response http_status=${response.status}');
      final data = response.data as Map;
      debugPrint('[SOS] event=submit_result status=${data['status']} success=${data['success']} saved=${data['notification_saved']} caregivers=${data['notified_caregivers']}');
      final accepted = (data['notified_caregivers'] as num?)?.toInt() ?? 0;
      return SosResult(status: accepted > 0 ? SosStatus.alertSent : SosStatus.failed, message: accepted > 0 ? 'SOS saved. Push accepted for $accepted caregiver(s). Receipt is not confirmed.${location == null ? " GPS unavailable." : ""}' : (data['notification_saved'] == true ? 'SOS saved, but no push was confirmed. Call your caregiver or 999.' : 'SOS push could not be confirmed. Call your caregiver or 999.'), triggeredAt:now, location:location, alertId:data['alert_id']?.toString(), notificationSent:accepted > 0);
    } on FunctionException catch (error) {
      debugPrint('[SOS] event=function_error http_status=${error.status}');
      return SosResult(status:SosStatus.failed,message:'SOS submission could not be confirmed. Call your caregiver or 999.',triggeredAt:now,location:location);
    } catch (error) {
      debugPrint('[SOS] event=submit_error type=${error.runtimeType}');
      return SosResult(status:SosStatus.failed,message:'SOS submission could not be confirmed. Call your caregiver or 999.',triggeredAt:now,location:location); }
    finally { _isProcessingSos = false; }
  }

  static Future<List<Map<String, dynamic>>> getResponses(String alertId) async {
    final rows = await Supabase.instance.client.rpc('get_sos_responses',
      params: {'p_alert_id': alertId}).timeout(const Duration(seconds: 8));
    return List<Map<String, dynamic>>.from(rows);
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

  /// Finds the closest active branch from the Contact Us directory.
  /// Do not claim a nearest branch when directory coordinates are incomplete.
  Future<NearbyHospital> findNearestContactBranch() async {
    final position = await _locationService.getCurrentPosition();
    final rows = await Supabase.instance.client
        .from('hospital_branches')
        .select('id,hospital_name,address,phone_number,latitude,longitude')
        .eq('is_active', true)
        .timeout(const Duration(seconds: 10));
    NearbyHospital? nearest;
    for (final row in rows) {
      final lat = (row['latitude'] as num?)?.toDouble();
      final lon = (row['longitude'] as num?)?.toDouble();
      if (lat == null || lon == null || !lat.isFinite || !lon.isFinite ||
          lat.abs() > 90 || lon.abs() > 180 || (lat == 0 && lon == 0)) {
        throw const HospitalServiceException(
          'Hospital directory locations are incomplete. For emergencies, call 999.',
        );
      }
      final distance = Geolocator.distanceBetween(
        position.latitude, position.longitude, lat, lon,
      );
      if (nearest == null || distance < nearest.distanceMeters) {
        nearest = NearbyHospital(
          id: row['id'].toString(),
          name: row['hospital_name'].toString(),
          latitude: lat, longitude: lon, distanceMeters: distance,
          emergencyStatus: HospitalEmergencyStatus.unknown,
          phoneNumber: row['phone_number']?.toString().trim(),
          address: row['address']?.toString(),
        );
      }
    }
    if (nearest == null) {
      throw const HospitalServiceException(
        'No active hospital branches are available. For emergencies, call 999.',
      );
    }
    final phone = nearest.phoneNumber ?? '';
    if (!RegExp(r'^\+?[0-9 ()-]{7,20}$').hasMatch(phone) ||
        phone.replaceAll(RegExp(r'\D'), '').length < 7 ||
        phone.replaceAll(RegExp(r'\D'), '').length > 15) {
      throw const HospitalServiceException(
        'Nearest branch has no valid phone number. For emergencies, call 999.',
      );
    }
    return nearest;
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
