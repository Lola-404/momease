import 'dart:async';

import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:geolocator/geolocator.dart';

import 'package:http/http.dart' as http;

/// Represents the user's current location and address.

class LocationDetails {
  final double latitude;

  final double longitude;

  final double accuracy;

  final DateTime timestamp;

  final String? houseNumber;

  final String? road;

  final String? neighbourhood;

  final String? city;

  final String? district;

  final String? state;

  final String? postcode;

  final String? country;

  final String? formattedAddress;

  final bool addressAvailable;

  /// User-confirmed address; GPS coordinates remain unchanged.
  final String? manualAddress;

  const LocationDetails({
    required this.latitude,

    required this.longitude,

    required this.accuracy,

    required this.timestamp,

    this.houseNumber,

    this.road,

    this.neighbourhood,

    this.city,

    this.district,

    this.state,

    this.postcode,

    this.country,

    this.formattedAddress,

    this.addressAvailable = false,
    this.manualAddress,
  });

  /// Returns a readable location for the SOS screen.

  String get displayAddress {
    final address = manualAddress?.trim().isNotEmpty == true
        ? manualAddress!.trim()
        : formattedAddress?.trim();

    if (address != null && address.isNotEmpty) {
      return address;
    }

    return 'Address unavailable. GPS coordinates are available.';
  }

  bool get isAddressManuallyEdited => manualAddress?.trim().isNotEmpty == true;

  bool get hasHouseNumber => houseNumber?.trim().isNotEmpty == true;

  LocationDetails withManualAddress(String? value) => LocationDetails(
    latitude: latitude,
    longitude: longitude,
    accuracy: accuracy,
    timestamp: timestamp,
    houseNumber: houseNumber,
    road: road,
    neighbourhood: neighbourhood,
    city: city,
    district: district,
    state: state,
    postcode: postcode,
    country: country,
    formattedAddress: formattedAddress,
    addressAvailable: addressAvailable,
    manualAddress: value?.trim().isNotEmpty == true ? value!.trim() : null,
  );

  /// Returns latitude and longitude as a readable string.

  String get coordinates {
    return '${latitude.toStringAsFixed(6)}, '
        '${longitude.toStringAsFixed(6)}';
  }

  /// Returns GPS accuracy in metres.

  String get accuracyText {
    return '±${accuracy.toStringAsFixed(0)} m';
  }

  /// Google Maps URL for sharing precise GPS coordinates.

  ///

  /// This does not require a Google Maps API key.

  String get mapUrl {
    return 'https://www.google.com/maps/search/'
        '?api=1&query=$latitude,$longitude';
  }

  /// OpenStreetMap URL for viewing the location.

  String get openStreetMapUrl {
    return 'https://www.openstreetmap.org/'
        '?mlat=$latitude&mlon=$longitude'
        '#map=18/$latitude/$longitude';
  }

  /// Message that can be shared with a linked caregiver.

  String get sosLocationMessage {
    return 'MomEase SOS Emergency Alert\n'
        'Location: $displayAddress\n'
        'Coordinates: $coordinates\n'
        'GPS Accuracy: $accuracyText\n'
        'Map: $openStreetMapUrl';
  }

  /// Converts the location into a map for future database storage.

  Map<String, dynamic> toJson() {
    return {
      'latitude': latitude,

      'longitude': longitude,

      'accuracy': accuracy,

      'timestamp': timestamp.toUtc().toIso8601String(),

      'house_number': houseNumber,

      'road': road,

      'neighbourhood': neighbourhood,

      'city': city,

      'district': district,

      'state': state,

      'postcode': postcode,

      'country': country,

      'formatted_address': formattedAddress,

      'address_available': addressAvailable,

      'map_url': openStreetMapUrl,
    };
  }
}

/// Exception used for location-related errors.

class LocationServiceException implements Exception {
  final String message;

  const LocationServiceException(this.message);

  @override
  String toString() => message;
}

/// Handles GPS location and OpenStreetMap reverse geocoding.

///

/// GPS coordinates are obtained directly from the device.

/// Address information is retrieved using Nominatim.

class LocationService {
  static const String _nominatimBaseUrl =
      'https://nominatim.openstreetmap.org/reverse';

  static const Duration _locationTimeout = Duration(seconds: 20);

  static const Duration _requestTimeout = Duration(seconds: 12);

  // Identify the application when accessing Nominatim.

  //

  // Before deployment, replace the email with a real

  // project contact email if required by the service policy.

  static const String _userAgent = 'MomEase-FYP/1.0';

  static const String _acceptLanguage = 'en';

  // Optional Google Geocoding fallback. Configure through --dart-define.
  // Do not embed a production API key in the app: use a secured backend
  // for production and restrict any development key appropriately.
  static const String _googleGeocodingKey = String.fromEnvironment(
    'GOOGLE_GEOCODING_API_KEY',
  );
  static const String _googleGeocodingUrl =
      'https://maps.googleapis.com/maps/api/geocode/json';

  final http.Client _httpClient;

  LocationService({http.Client? httpClient})
    : _httpClient = httpClient ?? http.Client();

  /// Checks whether device location services are enabled.

  Future<bool> isLocationEnabled() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();

      debugPrint('[LocationService] Location service enabled: $enabled');

      return enabled;
    } catch (error) {
      debugPrint('[LocationService] Failed to check location service: $error');

      return false;
    }
  }

  /// Checks current location permission.

  Future<LocationPermission> checkPermission() async {
    final permission = await Geolocator.checkPermission();

    debugPrint('[LocationService] Current permission: $permission');

    return permission;
  }

  /// Requests location permission when necessary.

  ///

  /// Throws a readable exception if permission is unavailable.

  Future<LocationPermission> ensureLocationPermission() async {
    debugPrint('[LocationService] Checking location requirements');

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      debugPrint('[LocationService] Device location service is disabled');

      throw const LocationServiceException(
        'Location services are turned off. '
        'Please enable GPS and try again.',
      );
    }

    var permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      debugPrint('[LocationService] Requesting location permission');

      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      debugPrint('[LocationService] Location permission denied');

      throw const LocationServiceException(
        'Location permission was denied. '
        'Please allow location access to use SOS.',
      );
    }

    if (permission == LocationPermission.deniedForever) {
      debugPrint('[LocationService] Location permission permanently denied');

      throw const LocationServiceException(
        'Location permission is permanently denied. '
        'Please enable it in your device settings.',
      );
    }

    debugPrint('[LocationService] Location permission granted: $permission');

    return permission;
  }

  /// Opens the application's location permission settings.

  Future<bool> openAppSettings() async {
    debugPrint('[LocationService] Opening application settings');

    return Geolocator.openAppSettings();
  }

  /// Opens the device's location service settings.

  Future<bool> openLocationSettings() async {
    debugPrint('[LocationService] Opening location settings');

    return Geolocator.openLocationSettings();
  }

  /// Gets a fresh GPS position.

  ///

  /// This method does not use cached coordinates as the

  /// primary source because SOS needs a current location.

  Future<Position> getCurrentPosition() async {
    await ensureLocationPermission();

    debugPrint('[LocationService] Requesting current GPS position');

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,

          timeLimit: _locationTimeout,
        ),
      );

      debugPrint(
        '[LocationService] GPS acquired. '
        'Accuracy: ${position.accuracy.toStringAsFixed(1)}m',
      );

      return position;
    } on TimeoutException {
      debugPrint('[LocationService] GPS request timed out');

      throw const LocationServiceException(
        'Unable to get your current location in time. '
        'Please move to an open area and try again.',
      );
    } on LocationServiceDisabledException {
      debugPrint('[LocationService] GPS disabled during request');

      throw const LocationServiceException(
        'Location services are disabled. '
        'Please enable GPS and try again.',
      );
    } on PermissionDeniedException {
      debugPrint('[LocationService] Permission denied during GPS request');

      throw const LocationServiceException(
        'Location access was denied. '
        'Please check your location permission.',
      );
    } catch (error) {
      debugPrint('[LocationService] GPS request failed: $error');

      throw const LocationServiceException(
        'Unable to retrieve your current location. '
        'Please try again.',
      );
    }
  }

  /// Gets current GPS coordinates and attempts to resolve

  /// the full address using Nominatim.

  ///

  /// If reverse geocoding fails, GPS coordinates are still

  /// returned so SOS can continue using the coordinates.

  Future<LocationDetails> getCurrentLocation() async {
    debugPrint('[LocationService] Starting current location retrieval');

    final position = await getCurrentPosition();

    var address = await reverseGeocode(
      latitude: position.latitude,

      longitude: position.longitude,
    );

    // Only try a second provider when OSM has no house number.
    // A nearby rooftop is not proof of the user's actual door number.
    if (address?.houseNumber == null && _googleGeocodingKey.isNotEmpty) {
      final googleAddress = await _reverseGeocodeGoogle(
        latitude: position.latitude,
        longitude: position.longitude,
        gpsAccuracy: position.accuracy,
      );
      if (googleAddress != null) {
        address = googleAddress;
      }
    }

    final details = LocationDetails(
      latitude: position.latitude,

      longitude: position.longitude,

      accuracy: position.accuracy,

      timestamp: position.timestamp,

      houseNumber: address?.houseNumber,

      road: address?.road,

      neighbourhood: address?.neighbourhood,

      city: address?.city,

      district: address?.district,

      state: address?.state,

      postcode: address?.postcode,

      country: address?.country,

      formattedAddress: address?.formattedAddress,

      addressAvailable: address != null,
    );

    debugPrint(
      '[LocationService] Location retrieval completed. '
      'Address available: ${details.addressAvailable}',
    );

    return details;
  }

  /// Refreshes GPS coordinates and address information.

  Future<LocationDetails> refreshLocation() async {
    debugPrint('[LocationService] Refreshing current location');

    return getCurrentLocation();
  }

  /// Converts latitude and longitude to a readable address.

  ///

  /// Returns null if the address cannot be retrieved.

  /// A failed address lookup must not prevent an SOS alert.

  Future<ResolvedAddress?> reverseGeocode({
    required double latitude,

    required double longitude,
  }) async {
    debugPrint('[LocationService] Starting Nominatim reverse geocoding');

    final uri = Uri.parse(_nominatimBaseUrl).replace(
      queryParameters: {
        'format': 'jsonv2',

        'lat': latitude.toString(),

        'lon': longitude.toString(),

        'zoom': '18',

        'addressdetails': '1',
      },
    );

    try {
      final response = await _httpClient
          .get(
            uri,

            headers: {
              'User-Agent': _userAgent,

              'Accept': 'application/json',

              'Accept-Language': _acceptLanguage,
            },
          )
          .timeout(_requestTimeout);

      if (response.statusCode != 200) {
        debugPrint(
          '[LocationService] Nominatim returned '
          'HTTP ${response.statusCode}',
        );

        return null;
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map<String, dynamic>) {
        debugPrint('[LocationService] Invalid Nominatim response format');

        return null;
      }

      final addressData = decoded['address'];

      if (addressData is! Map<String, dynamic>) {
        debugPrint('[LocationService] No address data found');

        return null;
      }

      final result = ResolvedAddress.fromNominatim(decoded);

      debugPrint('[LocationService] Reverse geocoding successful');

      return result;
    } on TimeoutException {
      debugPrint('[LocationService] Reverse geocoding timed out');

      return null;
    } on FormatException {
      debugPrint('[LocationService] Invalid reverse geocoding JSON');

      return null;
    } catch (error) {
      debugPrint('[LocationService] Reverse geocoding failed: $error');

      return null;
    }
  }

  /// Optional secondary reverse-geocoding lookup.
  /// Accepts only a close ROOFTOP result with a street number.
  /// Even then the number is map-estimated, not user-confirmed.
  Future<ResolvedAddress?> _reverseGeocodeGoogle({
    required double latitude,
    required double longitude,
    required double gpsAccuracy,
  }) async {
    if (gpsAccuracy > 20) {
      debugPrint(
        '[LocationService] Google house-number lookup skipped: '
        'GPS accuracy too low',
      );
      return null;
    }

    final uri = Uri.parse(_googleGeocodingUrl).replace(
      queryParameters: {
        'latlng': '$latitude,$longitude',
        'language': 'en',
        'key': _googleGeocodingKey,
      },
    );

    try {
      debugPrint('[LocationService] Trying Google house-number lookup');
      final response = await _httpClient.get(uri).timeout(_requestTimeout);
      if (response.statusCode != 200) {
        debugPrint(
          '[LocationService] Google geocoding HTTP '
          '${response.statusCode}',
        );
        return null;
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic> || decoded['status'] != 'OK') {
        debugPrint(
          '[LocationService] Google geocoding unavailable: '
          '${decoded is Map ? decoded['status'] : 'invalid response'}',
        );
        return null;
      }
      final results = decoded['results'];
      if (results is! List) return null;

      for (final item in results) {
        if (item is! Map<String, dynamic>) continue;
        final geometry = item['geometry'];
        if (geometry is! Map<String, dynamic> ||
            geometry['location_type'] != 'ROOFTOP') {
          continue;
        }
        final point = geometry['location'];
        if (point is! Map<String, dynamic>) continue;
        final lat = point['lat'];
        final lng = point['lng'];
        if (lat is! num || lng is! num) continue;
        final metres = Geolocator.distanceBetween(
          latitude,
          longitude,
          lat.toDouble(),
          lng.toDouble(),
        );
        if (metres > 10) continue;

        final components = item['address_components'];
        if (components is! List) continue;
        String? component(String type) {
          for (final entry in components) {
            if (entry is! Map<String, dynamic>) continue;
            final types = entry['types'];
            if (types is List && types.contains(type)) {
              final value = entry['long_name'];
              if (value is String && value.trim().isNotEmpty) {
                return value.trim();
              }
            }
          }
          return null;
        }

        final number = component('street_number');
        if (number == null) continue;
        final full = item['formatted_address'];
        if (full is! String || full.trim().isEmpty) continue;
        debugPrint(
          '[LocationService] Google returned a nearby rooftop '
          'address with house number (not user-confirmed)',
        );
        return ResolvedAddress(
          houseNumber: number,
          road: component('route'),
          neighbourhood: component('sublocality'),
          city: component('locality'),
          district: component('administrative_area_level_2'),
          state: component('administrative_area_level_1'),
          postcode: component('postal_code'),
          country: component('country'),
          formattedAddress: full.trim(),
        );
      }
      debugPrint(
        '[LocationService] No sufficiently close rooftop '
        'house number found',
      );
      return null;
    } on TimeoutException {
      debugPrint('[LocationService] Google geocoding timed out');
      return null;
    } catch (error) {
      debugPrint('[LocationService] Google geocoding error: $error');
      return null;
    }
  }

  /// Creates LocationDetails directly from a GPS position.

  ///

  /// Useful if address lookup is unavailable.

  LocationDetails fromPosition(Position position) {
    return LocationDetails(
      latitude: position.latitude,

      longitude: position.longitude,

      accuracy: position.accuracy,

      timestamp: position.timestamp,
    );
  }

  /// Closes the HTTP client when the service is no longer needed.

  void dispose() {
    debugPrint('[LocationService] Disposing HTTP client');

    _httpClient.close();
  }
}

/// Address returned by OpenStreetMap Nominatim.

class ResolvedAddress {
  final String? houseNumber;

  final String? road;

  final String? neighbourhood;

  final String? city;

  final String? district;

  final String? state;

  final String? postcode;

  final String? country;

  final String? formattedAddress;

  const ResolvedAddress({
    this.houseNumber,

    this.road,

    this.neighbourhood,

    this.city,

    this.district,

    this.state,

    this.postcode,

    this.country,

    this.formattedAddress,
  });

  /// Converts Nominatim JSON into readable address fields.

  factory ResolvedAddress.fromNominatim(Map<String, dynamic> json) {
    final rawAddress = json['address'];

    final address = rawAddress is Map<String, dynamic>
        ? rawAddress
        : <String, dynamic>{};

    String? readValue(String key) {
      final value = address[key];

      if (value == null) return null;

      final text = value.toString().trim();

      return text.isEmpty ? null : text;
    }

    String? firstAvailable(List<String> keys) {
      for (final key in keys) {
        final value = readValue(key);

        if (value != null) return value;
      }

      return null;
    }

    final houseNumber = readValue('house_number');

    final road = firstAvailable([
      'road',

      'residential',

      'pedestrian',

      'street',

      'path',
    ]);

    final neighbourhood = firstAvailable([
      'neighbourhood',

      'suburb',

      'quarter',

      'residential',

      'city_district',
    ]);

    final city = firstAvailable([
      'city',

      'town',

      'municipality',

      'village',

      'hamlet',
    ]);

    final district = firstAvailable(['district', 'county', 'state_district']);

    final state = readValue('state');

    final postcode = readValue('postcode');

    final country = readValue('country');

    final rawDisplayName = json['display_name'];

    final displayName = rawDisplayName is String ? rawDisplayName.trim() : '';

    // Nominatim can supply house_number separately from display_name.
    // Include it only when actually returned by the geocoding service.
    final hasNumber = houseNumber != null && houseNumber.isNotEmpty;
    final alreadyIncluded =
        hasNumber &&
        displayName
            .split(',')
            .any(
              (part) => part.trim().toLowerCase() == houseNumber.toLowerCase(),
            );
    final completeDisplayName = hasNumber && !alreadyIncluded
        ? '$houseNumber, $displayName'
        : displayName;

    return ResolvedAddress(
      houseNumber: houseNumber,

      road: road,

      neighbourhood: neighbourhood,

      city: city,

      district: district,

      state: state,

      postcode: postcode,

      country: country,

      formattedAddress: completeDisplayName.isEmpty
          ? null
          : completeDisplayName,
    );
  }
}
