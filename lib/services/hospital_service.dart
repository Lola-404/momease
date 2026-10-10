import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

/// Emergency service information available in OpenStreetMap.
///
/// This enum distinguishes hospitals with explicitly tagged
/// emergency facilities from hospitals whose emergency
/// capabilities are unknown.
enum HospitalEmergencyStatus {
  confirmed,
  unavailable,
  unknown,
}

/// Represents a hospital returned by OpenStreetMap.
class NearbyHospital {
  final String id;
  final String name;
  final double latitude;
  final double longitude;
  final double distanceMeters;

  final String? phoneNumber;
  final String? address;
  final String? website;
  final String? openingHours;

  final HospitalEmergencyStatus emergencyStatus;

  const NearbyHospital({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.distanceMeters,
    required this.emergencyStatus,
    this.phoneNumber,
    this.address,
    this.website,
    this.openingHours,
  });

  /// True if the hospital has a phone number.
  bool get hasPhoneNumber {
    return phoneNumber != null &&
        phoneNumber!.trim().isNotEmpty;
  }

  /// True if OSM explicitly indicates emergency services.
  bool get hasConfirmedEmergency {
    return emergencyStatus == HospitalEmergencyStatus.confirmed;
  }

  /// Human-readable distance.
  String get distanceText {
    if (distanceMeters < 1000) {
      return '${distanceMeters.round()} m';
    }

    return '${(distanceMeters / 1000).toStringAsFixed(1)} km';
  }

  /// Human-readable emergency service information.
  String get emergencyStatusText {
    switch (emergencyStatus) {
      case HospitalEmergencyStatus.confirmed:
        return 'Emergency service listed';

      case HospitalEmergencyStatus.unavailable:
        return 'Emergency service not listed as available';

      case HospitalEmergencyStatus.unknown:
        return 'Emergency service not verified';
    }
  }

  /// Coordinates for Flutter Map.
  LatLng get coordinates {
    return LatLng(latitude, longitude);
  }

  /// OpenStreetMap link for the hospital.
  String get mapUrl {
    return 'https://www.openstreetmap.org/'
        '?mlat=$latitude&mlon=$longitude'
        '#map=17/$latitude/$longitude';
  }

  /// Converts the hospital information to JSON.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'latitude': latitude,
      'longitude': longitude,
      'distance_meters': distanceMeters,
      'phone_number': phoneNumber,
      'address': address,
      'website': website,
      'opening_hours': openingHours,
      'emergency_status': emergencyStatus.name,
      'map_url': mapUrl,
    };
  }
}

/// Result of a nearby hospital search.
class HospitalSearchResult {
  final List<NearbyHospital> hospitals;
  final int searchRadiusMeters;
  final DateTime searchedAt;

  const HospitalSearchResult({
    required this.hospitals,
    required this.searchRadiusMeters,
    required this.searchedAt,
  });

  bool get hasHospitals => hospitals.isNotEmpty;

  /// Hospitals with a publicly listed telephone number.
  List<NearbyHospital> get callableHospitals {
    return hospitals
        .where((hospital) => hospital.hasPhoneNumber)
        .toList();
  }

  /// Closest hospital by straight-line distance.
  ///
  /// This does not guarantee that the hospital has an
  /// emergency department or a telephone number.
  NearbyHospital? get nearestHospital {
    if (hospitals.isEmpty) return null;

    final sorted = [...hospitals]
      ..sort(
        (a, b) => a.distanceMeters.compareTo(b.distanceMeters),
      );

    return sorted.first;
  }

  /// Closest hospital with a phone number.
  NearbyHospital? get nearestCallableHospital {
    final callable = callableHospitals;

    if (callable.isEmpty) return null;

    callable.sort(
      (a, b) => a.distanceMeters.compareTo(b.distanceMeters),
    );

    return callable.first;
  }

  /// Closest hospital with explicitly listed emergency
  /// services and a phone number.
  NearbyHospital? get nearestConfirmedEmergencyHospital {
    final eligible = hospitals
        .where(
          (hospital) =>
              hospital.hasPhoneNumber &&
              hospital.hasConfirmedEmergency,
        )
        .toList();

    if (eligible.isEmpty) return null;

    eligible.sort(
      (a, b) => a.distanceMeters.compareTo(b.distanceMeters),
    );

    return eligible.first;
  }

  /// Preferred hospital for the Call Nearest Hospital action.
  ///
  /// Prioritises confirmed emergency facilities with
  /// telephone numbers. Otherwise uses the nearest
  /// callable hospital as a fallback.
  NearbyHospital? get recommendedHospital {
    return nearestConfirmedEmergencyHospital ??
        nearestCallableHospital;
  }
}

/// Exception for hospital search and telephone errors.
class HospitalServiceException implements Exception {
  final String message;

  const HospitalServiceException(this.message);

  @override
  String toString() => message;
}

/// Searches nearby hospitals using OpenStreetMap Overpass API.
///
/// No paid API key is required.
///
/// Public Overpass servers are shared infrastructure and
/// should only be used for low-volume development/testing.
/// They must not be treated as a guaranteed emergency
/// dispatch or hospital directory service.
class HospitalService {
  static const String _primaryOverpassUrl =
      'https://overpass.kumi.systems/api/interpreter';

  static const String _fallbackOverpassUrl =
      'https://overpass-api.de/api/interpreter';

  static const Duration _requestTimeout =
      Duration(seconds: 18);

  static const Duration _cacheDuration =
      Duration(minutes: 5);

  static const List<int> _searchRadii = [
    5000,
    10000,
    20000,
  ];

  static const Distance _distanceCalculator = Distance();

  final http.Client _httpClient;

  HospitalSearchResult? _cachedResult;
  double? _cachedLatitude;
  double? _cachedLongitude;

  HospitalService({http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  /// Searches nearby hospitals.
  ///
  /// Search begins at 5 km, then expands to 10 km and
  /// 20 km when no suitable callable hospital is found.
  ///
  /// Returns hospitals sorted by distance.
  Future<HospitalSearchResult> findNearbyHospitals({
    required double latitude,
    required double longitude,
    bool forceRefresh = false,
  }) async {
    debugPrint(
      '[HospitalService] Starting nearby hospital search',
    );

    _validateCoordinates(latitude, longitude);

    if (!forceRefresh &&
        _canUseCache(latitude, longitude)) {
      debugPrint(
        '[HospitalService] Returning cached hospital results',
      );

      return _cachedResult!;
    }

    HospitalServiceException? lastError;
    HospitalSearchResult? lastSuccessfulResult;

    for (final radius in _searchRadii) {
      debugPrint(
        '[HospitalService] Searching within ${radius ~/ 1000} km',
      );

      try {
        final hospitals = await _queryHospitals(
          latitude: latitude,
          longitude: longitude,
          radiusMeters: radius,
        );

        final result = HospitalSearchResult(
          hospitals: hospitals,
          searchRadiusMeters: radius,
          searchedAt: DateTime.now(),
        );

        lastSuccessfulResult = result;

        debugPrint(
          '[HospitalService] Found ${hospitals.length} hospitals. '
          'Callable: ${result.callableHospitals.length}',
        );

        // Stop early if a callable emergency hospital
        // has been found in the current search radius.
        if (result.nearestConfirmedEmergencyHospital != null) {
          _saveCache(result, latitude, longitude);
          return result;
        }

        // Continue expanding when no confirmed emergency
        // hospital with a phone number has been found.
      } on HospitalServiceException catch (error) {
        lastError = error;

        debugPrint(
          '[HospitalService] Search failed: ${error.message}',
        );
      }
    }

    if (lastSuccessfulResult != null) {
      _saveCache(
        lastSuccessfulResult,
        latitude,
        longitude,
      );

      return lastSuccessfulResult;
    }

    throw lastError ??
        const HospitalServiceException(
          'Unable to search nearby hospitals. '
          'Please check your internet connection.',
        );
  }

  /// Returns the recommended hospital.
  Future<NearbyHospital?> findRecommendedHospital({
    required double latitude,
    required double longitude,
    bool forceRefresh = false,
  }) async {
    final result = await findNearbyHospitals(
      latitude: latitude,
      longitude: longitude,
      forceRefresh: forceRefresh,
    );

    final hospital = result.recommendedHospital;

    debugPrint(
      '[HospitalService] Recommended hospital available: '
      '${hospital != null}',
    );

    return hospital;
  }

  /// Searches hospitals from the Overpass API.
  Future<List<NearbyHospital>> _queryHospitals({
    required double latitude,
    required double longitude,
    required int radiusMeters,
  }) async {
    final query = '''
[out:json][timeout:15];
(
  node["amenity"="hospital"](around:$radiusMeters,$latitude,$longitude);
  way["amenity"="hospital"](around:$radiusMeters,$latitude,$longitude);
  relation["amenity"="hospital"](around:$radiusMeters,$latitude,$longitude);
);
out center tags;
''';

    final endpoints = [
      _primaryOverpassUrl,
      _fallbackOverpassUrl,
    ];

    HospitalServiceException? lastError;

    for (final endpoint in endpoints) {
      try {
        debugPrint(
          '[HospitalService] Sending Overpass request',
        );

        final response = await _httpClient
            .post(
              Uri.parse(endpoint),
              headers: {
                'Content-Type':
                    'application/x-www-form-urlencoded',
                'Accept': 'application/json',
              },
              body: {
                'data': query,
              },
            )
            .timeout(_requestTimeout);

        if (response.statusCode != 200) {
          debugPrint(
            '[HospitalService] Overpass returned '
            'HTTP ${response.statusCode}',
          );

          lastError = HospitalServiceException(
            'Hospital search service returned '
            'HTTP ${response.statusCode}.',
          );

          continue;
        }

        final decoded = jsonDecode(response.body);

        if (decoded is! Map<String, dynamic>) {
          lastError = const HospitalServiceException(
            'Invalid hospital search response.',
          );

          continue;
        }

        final elements = decoded['elements'];

        if (elements is! List) {
          lastError = const HospitalServiceException(
            'Hospital data is unavailable.',
          );

          continue;
        }

        final hospitals = <NearbyHospital>[];
        final seenIds = <String>{};

        for (final element in elements) {
          if (element is! Map<String, dynamic>) {
            continue;
          }

          final hospital = _parseHospital(
            element,
            userLatitude: latitude,
            userLongitude: longitude,
          );

          if (hospital == null) continue;

          if (seenIds.add(hospital.id)) {
            hospitals.add(hospital);
          }
        }

        hospitals.sort(
          (a, b) =>
              a.distanceMeters.compareTo(b.distanceMeters),
        );

        debugPrint(
          '[HospitalService] Overpass request successful',
        );

        return hospitals;
      } on TimeoutException {
        debugPrint(
          '[HospitalService] Overpass request timed out',
        );

        lastError = const HospitalServiceException(
          'Hospital search timed out. Please try again.',
        );
      } on FormatException {
        debugPrint(
          '[HospitalService] Invalid Overpass JSON response',
        );

        lastError = const HospitalServiceException(
          'Unable to read hospital information.',
        );
      } catch (error) {
        debugPrint(
          '[HospitalService] Overpass request error: $error',
        );

        lastError = const HospitalServiceException(
          'Unable to connect to the hospital search service.',
        );
      }
    }

    throw lastError ??
        const HospitalServiceException(
          'Unable to retrieve nearby hospitals.',
        );
  }

  /// Converts an Overpass element into a hospital object.
  NearbyHospital? _parseHospital(
    Map<String, dynamic> element, {
    required double userLatitude,
    required double userLongitude,
  }) {
    final type = element['type'];
    final id = element['id'];

    if (type == null || id == null) {
      return null;
    }

    final rawTags = element['tags'];

    if (rawTags is! Map) {
      return null;
    }

    final tags = rawTags.map(
      (key, value) => MapEntry(
        key.toString(),
        value.toString(),
      ),
    );

    final name = _firstNonEmpty(tags, [
      'name:en',
      'name',
      'official_name',
    ]);

    if (name == null) {
      return null;
    }

    final rawCenter = element['center'];

    double? latitude;
    double? longitude;

    if (element['lat'] is num &&
        element['lon'] is num) {
      latitude = (element['lat'] as num).toDouble();
      longitude = (element['lon'] as num).toDouble();
    } else if (rawCenter is Map) {
      final centerLat = rawCenter['lat'];
      final centerLon = rawCenter['lon'];

      if (centerLat is num && centerLon is num) {
        latitude = centerLat.toDouble();
        longitude = centerLon.toDouble();
      }
    }

    if (latitude == null || longitude == null) {
      return null;
    }

    final distanceMeters = _distanceCalculator.as(
      LengthUnit.Meter,
      LatLng(userLatitude, userLongitude),
      LatLng(latitude, longitude),
    );

    final phoneNumber = _firstNonEmpty(tags, [
      'contact:phone',
      'phone',
      'contact:mobile',
    ]);

    final website = _firstNonEmpty(tags, [
      'contact:website',
      'website',
    ]);

    final openingHours = _firstNonEmpty(tags, [
      'opening_hours',
    ]);

    final address = _buildAddress(tags);

    final emergencyStatus = _readEmergencyStatus(tags);

    return NearbyHospital(
      id: '$type/$id',
      name: name,
      latitude: latitude,
      longitude: longitude,
      distanceMeters: distanceMeters,
      phoneNumber: phoneNumber,
      address: address,
      website: website,
      openingHours: openingHours,
      emergencyStatus: emergencyStatus,
    );
  }

  /// Reads emergency facility information from OSM tags.
  HospitalEmergencyStatus _readEmergencyStatus(
    Map<String, String> tags,
  ) {
    final emergency =
        tags['emergency']?.trim().toLowerCase();

    if (emergency == 'yes') {
      return HospitalEmergencyStatus.confirmed;
    }

    if (emergency == 'no') {
      return HospitalEmergencyStatus.unavailable;
    }

    return HospitalEmergencyStatus.unknown;
  }

  /// Builds a readable address using available OSM tags.
  String? _buildAddress(Map<String, String> tags) {
    final fullAddress = _firstNonEmpty(tags, [
      'addr:full',
    ]);

    if (fullAddress != null) {
      return fullAddress;
    }

    final parts = <String>[];

    final houseNumber = _firstNonEmpty(tags, [
      'addr:housenumber',
    ]);

    final street = _firstNonEmpty(tags, [
      'addr:street',
    ]);

    final suburb = _firstNonEmpty(tags, [
      'addr:suburb',
      'addr:neighbourhood',
    ]);

    final city = _firstNonEmpty(tags, [
      'addr:city',
    ]);

    final postcode = _firstNonEmpty(tags, [
      'addr:postcode',
    ]);

    final state = _firstNonEmpty(tags, [
      'addr:state',
    ]);

    if (houseNumber != null) {
      parts.add(houseNumber);
    }

    if (street != null) {
      parts.add(street);
    }

    if (suburb != null) {
      parts.add(suburb);
    }

    if (postcode != null) {
      parts.add(postcode);
    }

    if (city != null) {
      parts.add(city);
    }

    if (state != null) {
      parts.add(state);
    }

    if (parts.isEmpty) {
      return null;
    }

    return parts.join(', ');
  }

  /// Returns the first available non-empty tag.
  String? _firstNonEmpty(
    Map<String, String> tags,
    List<String> keys,
  ) {
    for (final key in keys) {
      final value = tags[key]?.trim();

      if (value != null && value.isNotEmpty) {
        return value;
      }
    }

    return null;
  }

  /// Opens the Android phone dialer.
  ///
  /// Does not automatically place a phone call.
  /// The user confirms the call in the dialer.
  Future<bool> openHospitalDialer(
    NearbyHospital hospital,
  ) async {
    if (!hospital.hasPhoneNumber) {
      throw const HospitalServiceException(
        'This hospital does not have a listed phone number.',
      );
    }

    debugPrint(
      '[HospitalService] Opening hospital phone dialer',
    );

    return openPhoneDialer(hospital.phoneNumber!);
  }

  /// Opens a phone dialer with the given telephone number.
  ///
  /// Supports common phone number formats such as:
  /// +60 7-123 4567
  /// 07-1234567
  ///
  /// If the OSM tag contains multiple phone numbers,
  /// the first number is used.
  Future<bool> openPhoneDialer(String phoneNumber) async {
    final firstNumber = phoneNumber.split(';').first.trim();

    final normalizedNumber = firstNumber.replaceAll(
      RegExp(r'[^\d+]'),
      '',
    );

    if (normalizedNumber.isEmpty ||
        !RegExp(r'^\+?\d{3,15}$')
            .hasMatch(normalizedNumber)) {
      throw const HospitalServiceException(
        'The hospital phone number is invalid.',
      );
    }

    final uri = Uri(
      scheme: 'tel',
      path: normalizedNumber,
    );

    try {
      debugPrint(
        '[HospitalService] Launching phone dialer',
      );

      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched) {
        throw const HospitalServiceException(
          'Unable to open the phone dialer.',
        );
      }

      return true;
    } on HospitalServiceException {
      rethrow;
    } catch (error) {
      debugPrint(
        '[HospitalService] Phone dialer failed: $error',
      );

      throw const HospitalServiceException(
        'Unable to open the phone dialer. '
        'Please dial the number manually.',
      );
    }
  }

  /// Validates GPS coordinates.
  void _validateCoordinates(
    double latitude,
    double longitude,
  ) {
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      throw const HospitalServiceException(
        'Invalid GPS coordinates.',
      );
    }
  }

  /// Checks whether cached results can be reused.
  bool _canUseCache(
    double latitude,
    double longitude,
  ) {
    final result = _cachedResult;

    if (result == null ||
        _cachedLatitude == null ||
        _cachedLongitude == null) {
      return false;
    }

    final cacheAge = DateTime.now().difference(
      result.searchedAt,
    );

    if (cacheAge > _cacheDuration) {
      return false;
    }

    final movementMeters = _distanceCalculator.as(
      LengthUnit.Meter,
      LatLng(latitude, longitude),
      LatLng(_cachedLatitude!, _cachedLongitude!),
    );

    // Reuse nearby results when the user has moved
    // less than 250 metres within the cache duration.
    return movementMeters < 250;
  }

  /// Stores successful results in memory.
  void _saveCache(
    HospitalSearchResult result,
    double latitude,
    double longitude,
  ) {
    _cachedResult = result;
    _cachedLatitude = latitude;
    _cachedLongitude = longitude;

    debugPrint(
      '[HospitalService] Hospital results cached',
    );
  }

  /// Clears cached hospital results.
  void clearCache() {
    _cachedResult = null;
    _cachedLatitude = null;
    _cachedLongitude = null;

    debugPrint(
      '[HospitalService] Hospital cache cleared',
    );
  }

  /// Closes the HTTP client.
  void dispose() {
    debugPrint(
      '[HospitalService] Disposing HTTP client',
    );

    _httpClient.close();
  }
}
