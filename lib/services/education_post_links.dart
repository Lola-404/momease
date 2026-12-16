/// External learning links. Set MOMEASE_SHARE_BASE_URL at build time to a
/// verified, HTTPS App Link / Universal Link base, e.g. https://YOUR-DOMAIN/learn.
/// Do not invent a domain: it must be owned and configured for this app.
class EducationPostLinks {
  EducationPostLinks._();
  static const String _base = String.fromEnvironment(
    'MOMEASE_SHARE_BASE_URL',
    defaultValue: 'https://momease-learn.kyooi-pb22.workers.dev/learn',
  );
  static final RegExp _uuid = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  static bool get externalShareReady {
    final url = Uri.tryParse(_base);
    return url != null && url.scheme == 'https' && url.host.isNotEmpty &&
        url.pathSegments.isNotEmpty && url.pathSegments.last == 'learn' &&
        url.query.isEmpty && url.fragment.isEmpty;
  }

  static Uri internalUri(String id) => Uri(
    scheme: 'io.momease.app', host: 'learn', pathSegments: [id],
  );

  static Uri? externalUri(String id) {
    if (!externalShareReady || !_uuid.hasMatch(id)) return null;
    return Uri.parse('$_base/$id');
  }

  /// Accept only the custom app scheme, or our explicitly configured HTTPS host.
  static String? resourceIdFromUri(Uri uri) {
    final isCustom = uri.scheme == 'io.momease.app' && uri.host == 'learn' &&
        uri.pathSegments.length == 1;
    final configured = Uri.tryParse(_base);
    final isHttps = externalShareReady && uri.scheme == 'https' &&
        uri.host == configured!.host && uri.port == configured.port &&
        uri.pathSegments.length == configured.pathSegments.length + 1 &&
        uri.pathSegments.take(configured.pathSegments.length).join('/') ==
            configured.pathSegments.join('/');
    if (!isCustom && !isHttps) return null;
    if (uri.userInfo.isNotEmpty || uri.query.isNotEmpty || uri.fragment.isNotEmpty) return null;
    final id = uri.pathSegments.last;
    return _uuid.hasMatch(id) ? id : null;
  }

  /// Accept a bare MomEase URL or one embedded in shared text.
  static String? resourceIdFromText(String input) {
    final tokens = input.split(RegExp(r'\s+'));
    for (final rawToken in tokens) {
      final token = rawToken.replaceAll(RegExp(r'^[<\(\[\"\x27]+|[>\)\]\"\x27,;.!?]+$'), '');
      final uri = Uri.tryParse(token);
      if (uri == null) continue;
      final id = resourceIdFromUri(uri);
      if (id != null) return id;
    }
    return null;
  }
}
