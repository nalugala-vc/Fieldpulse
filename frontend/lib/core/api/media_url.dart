import 'package:fieldpulse/core/api/config.dart';

/// Rewrites checklist media URLs so physical devices can load MinIO/Django-hosted files.
///
/// Set **`--dart-define=MEDIA_BASE_URL=http://192.168.100.129:9000`** when MinIO is on
/// your LAN (port **9000** by default). If unset, [localhost], [127.0.0.1], [10.0.2.2],
/// and [minio] hosts are rewritten to [AppConfigs.appBaseUrl] (your `API_BASE_URL`).
///
/// If you proxy object storage through the API on :8000, use the same host as the API:
/// `MEDIA_BASE_URL=http://192.168.100.129:8000`.
abstract final class MediaUrl {
  static const String _fromEnv = String.fromEnvironment('MEDIA_BASE_URL');

  /// URL to pass to [Image.network] / browsers.
  static String resolve(String? url) {
    if (url == null || url.isEmpty) return '';

    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) return url;

    final override = _fromEnv.trim();
    if (override.isNotEmpty) {
      final normalized = override.endsWith('/')
          ? override.substring(0, override.length - 1)
          : override;
      final base = Uri.parse(
        normalized.contains('://') ? normalized : 'http://$normalized',
      );
      return uri
          .replace(
            scheme: base.scheme,
            host: base.host,
            port: base.hasPort ? base.port : null,
          )
          .toString();
    }

    const badHosts = {'localhost', '127.0.0.1', '10.0.2.2', 'minio'};
    if (!badHosts.contains(uri.host)) return url;

    final app = Uri.parse(AppConfigs.appBaseUrl);
    return uri
        .replace(
          scheme: app.scheme,
          host: app.host,
          port: app.hasPort ? app.port : null,
        )
        .toString();
  }
}
