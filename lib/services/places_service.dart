import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/address_suggestion.dart';

class PlacesService {
  PlacesService({
    http.Client? client,
  }) : _client = client ?? http.Client();

  final http.Client _client;

  static const String _baseUrl =
      'https://nominatim.openstreetmap.org';

  static const String _countryCode = 'my';

  /// User-Agent is required/recommended when using Nominatim.
  ///
  /// Keep this identifiable as the MomEase application rather than
  /// pretending to be a browser.
  static const String _userAgent =
      'MomEase-FYP-Flutter-App';

  /// Searches Malaysian addresses using OpenStreetMap Nominatim.
  ///
  /// This method should NOT be called on every keystroke.
  /// The AddressAutocompleteField should debounce user input before
  /// calling this method.
  Future<List<AddressSuggestion>> searchAddresses(
    String query, {
    int limit = 5,
  }) async {
    final String cleanedQuery = query.trim();

    if (cleanedQuery.length < 3) {
      return <AddressSuggestion>[];
    }

    final int safeLimit = limit.clamp(1, 10);

    final Uri uri = Uri.parse(
      '$_baseUrl/search',
    ).replace(
      queryParameters: <String, String>{
        'q': cleanedQuery,
        'format': 'jsonv2',
        'addressdetails': '1',
        'countrycodes': _countryCode,
        'limit': safeLimit.toString(),
        'dedupe': '1',
      },
    );

    try {
      final http.Response response = await _client
          .get(
            uri,
            headers: const <String, String>{
              'User-Agent': _userAgent,
              'Accept': 'application/json',
              'Accept-Language': 'en-MY,en;q=0.9',
            },
          )
          .timeout(
            const Duration(seconds: 10),
          );

      if (response.statusCode != 200) {
        throw PlacesServiceException(
          'Unable to search for addresses right now.',
          statusCode: response.statusCode,
        );
      }

      final dynamic decodedData = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      if (decodedData is! List) {
        throw const PlacesServiceException(
          'Invalid address search response.',
        );
      }

      final List<AddressSuggestion> suggestions =
          <AddressSuggestion>[];

      final Set<int> addedPlaceIds = <int>{};

      for (final dynamic item in decodedData) {
        if (item is! Map) {
          continue;
        }

        final Map<String, dynamic> json =
            Map<String, dynamic>.from(item);

        final AddressSuggestion suggestion =
            AddressSuggestion.fromNominatimJson(json);

        // Nominatim is already restricted with countrycodes=my,
        // but this provides an additional safety check.
        if (!suggestion.isMalaysia) {
          continue;
        }

        if (suggestion.displayName.trim().isEmpty) {
          continue;
        }

        // Avoid showing the same place more than once.
        if (suggestion.placeId != 0) {
          if (addedPlaceIds.contains(suggestion.placeId)) {
            continue;
          }

          addedPlaceIds.add(suggestion.placeId);
        }

        suggestions.add(suggestion);
      }

      return suggestions;
    } on PlacesServiceException {
      rethrow;
    } on FormatException {
      throw const PlacesServiceException(
        'Unable to read the address search results.',
      );
    } on http.ClientException {
      throw const PlacesServiceException(
        'Unable to connect to the address search service.',
      );
    } catch (error) {
      throw PlacesServiceException(
        _friendlyErrorMessage(error),
      );
    }
  }

  /// Converts unexpected errors into a user-friendly message.
  String _friendlyErrorMessage(Object error) {
    final String errorText = error.toString().toLowerCase();

    if (errorText.contains('timeout')) {
      return 'Address search took too long. Please try again.';
    }

    if (errorText.contains('socket') ||
        errorText.contains('network') ||
        errorText.contains('connection')) {
      return 'Please check your internet connection and try again.';
    }

    return 'Unable to search for addresses right now. Please try again.';
  }

  /// Close the HTTP client when this service is no longer needed.
  void dispose() {
    _client.close();
  }
}

/// Exception used specifically by PlacesService.
///
/// The UI should normally display [message] instead of raw HTTP/API errors.
class PlacesServiceException implements Exception {
  const PlacesServiceException(
    this.message, {
    this.statusCode,
  });

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}