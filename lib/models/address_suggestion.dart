class AddressSuggestion {
  final int placeId;
  final String displayName;
  final String address;
  final String city;
  final String state;
  final String postcode;
  final String country;
  final String countryCode;
  final double? latitude;
  final double? longitude;

  const AddressSuggestion({
    required this.placeId,
    required this.displayName,
    required this.address,
    required this.city,
    required this.state,
    required this.postcode,
    required this.country,
    required this.countryCode,
    this.latitude,
    this.longitude,
  });

  /// Creates an AddressSuggestion from a Nominatim API result.
  factory AddressSuggestion.fromNominatimJson(
    Map<String, dynamic> json,
  ) {
    final Map<String, dynamic> addressData =
        json['address'] is Map<String, dynamic>
            ? json['address'] as Map<String, dynamic>
            : <String, dynamic>{};

    final String displayName =
        json['display_name']?.toString().trim() ?? '';

    final String city = _firstNonEmpty([
      addressData['city'],
      addressData['town'],
      addressData['municipality'],
      addressData['village'],
      addressData['district'],
      addressData['county'],
    ]);

    final String state = _firstNonEmpty([
      addressData['state'],
      addressData['region'],
    ]);

    final String postcode =
        addressData['postcode']?.toString().trim() ?? '';

    final String country =
        addressData['country']?.toString().trim() ?? '';

    final String countryCode =
        addressData['country_code']?.toString().trim().toLowerCase() ?? '';

    final String road = _firstNonEmpty([
      addressData['road'],
      addressData['pedestrian'],
      addressData['residential'],
      addressData['footway'],
    ]);

    final String houseNumber =
        addressData['house_number']?.toString().trim() ?? '';

    final String building = _firstNonEmpty([
      addressData['building'],
      addressData['amenity'],
      addressData['shop'],
      addressData['office'],
      addressData['tourism'],
      addressData['leisure'],
    ]);

    final String neighbourhood = _firstNonEmpty([
      addressData['neighbourhood'],
      addressData['suburb'],
      addressData['quarter'],
    ]);

    final List<String> addressParts = [];

    if (building.isNotEmpty) {
      addressParts.add(building);
    }

    final String streetAddress = [
      houseNumber,
      road,
    ].where((part) => part.isNotEmpty).join(' ');

    if (streetAddress.isNotEmpty) {
      addressParts.add(streetAddress);
    }

    if (neighbourhood.isNotEmpty) {
      addressParts.add(neighbourhood);
    }

    String address = addressParts.join(', ');

    // Some Nominatim results may not contain enough individual
    // address components. In that case, use display_name so the
    // user still receives a usable address.
    if (address.isEmpty) {
      address = displayName;
    }

    return AddressSuggestion(
      placeId: _parseInt(json['place_id']),
      displayName: displayName,
      address: address,
      city: city,
      state: state,
      postcode: postcode,
      country: country,
      countryCode: countryCode,
      latitude: _parseDouble(json['lat']),
      longitude: _parseDouble(json['lon']),
    );
  }

  /// Short text suitable for the first line of an autocomplete result.
  String get primaryText {
    if (address.isNotEmpty) {
      return address;
    }

    return displayName;
  }

  /// Secondary location text shown under the address suggestion.
  String get secondaryText {
    final List<String> parts = [
      city,
      state,
      postcode,
    ].where((value) => value.trim().isNotEmpty).toList();

    return parts.join(', ');
  }

  /// Returns true when this result belongs to Malaysia.
  bool get isMalaysia {
    return countryCode.toLowerCase() == 'my';
  }

  /// Returns true when the main location information is available.
  bool get hasLocationDetails {
    return city.isNotEmpty ||
        state.isNotEmpty ||
        postcode.isNotEmpty;
  }

  /// Creates a copy with selected values changed.
  AddressSuggestion copyWith({
    int? placeId,
    String? displayName,
    String? address,
    String? city,
    String? state,
    String? postcode,
    String? country,
    String? countryCode,
    double? latitude,
    double? longitude,
  }) {
    return AddressSuggestion(
      placeId: placeId ?? this.placeId,
      displayName: displayName ?? this.displayName,
      address: address ?? this.address,
      city: city ?? this.city,
      state: state ?? this.state,
      postcode: postcode ?? this.postcode,
      country: country ?? this.country,
      countryCode: countryCode ?? this.countryCode,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'place_id': placeId,
      'display_name': displayName,
      'address': address,
      'city': city,
      'state': state,
      'postcode': postcode,
      'country': country,
      'country_code': countryCode,
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  static String _firstNonEmpty(
    List<dynamic> values,
  ) {
    for (final dynamic value in values) {
      if (value == null) {
        continue;
      }

      final String text = value.toString().trim();

      if (text.isNotEmpty) {
        return text;
      }
    }

    return '';
  }

  static int _parseInt(dynamic value) {
    if (value is int) {
      return value;
    }

    return int.tryParse(
          value?.toString() ?? '',
        ) ??
        0;
  }

  static double? _parseDouble(dynamic value) {
    if (value is double) {
      return value;
    }

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value?.toString() ?? '',
    );
  }

  @override
  String toString() {
    return 'AddressSuggestion('
        'placeId: $placeId, '
        'address: $address, '
        'city: $city, '
        'state: $state, '
        'postcode: $postcode'
        ')';
  }
}