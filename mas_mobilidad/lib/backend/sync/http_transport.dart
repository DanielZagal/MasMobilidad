/// Module: sync/http_transport.dart
/// Responsibility: Minimal HTTP JSON client abstraction and `dart:io`
///   implementation used by [GeminiFlashRestClient] so network transport can
///   be tested deterministically without live internet access.
/// +Movilidad Spec Alignment:
///   - Section 3: Powers asynchronous cloud sync without requiring third-party
///     HTTP packages.
/// Verification: Covered by `test/backend/gemini_and_async_sync_test.dart`.
library;

import 'dart:convert';
import 'dart:io';

import '../core/app_config.dart';

/// Immutable HTTP response wrapper.
class HttpTransportResponse {
  final int statusCode;
  final String body;

  const HttpTransportResponse({
    required this.statusCode,
    required this.body,
  });
}

/// Pluggable HTTP JSON POST interface.
abstract interface class HttpTransport {
  Future<HttpTransportResponse> postJson(
    Uri uri,
    Map<String, Object?> body, {
    Map<String, String> headers = const {},
    Duration timeout = const Duration(seconds: 20),
  });
}

/// Pure `dart:io` [HttpTransport] implementation using [HttpClient].
class DartIoHttpTransport implements HttpTransport {
  final HttpClient Function()? _clientFactory;

  const DartIoHttpTransport({this._clientFactory});

  @override
  Future<HttpTransportResponse> postJson(
    Uri uri,
    Map<String, Object?> body, {
    Map<String, String> headers = const {},
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final client = _clientFactory?.call() ?? HttpClient();
    client.connectionTimeout = timeout;

    try {
      final request = await client.postUrl(uri).timeout(timeout);
      request.headers.contentType = ContentType.json;
      headers.forEach(request.headers.set);

      final encoded = utf8.encode(jsonEncode(body));
      request.add(encoded);

      final response = await request.close().timeout(timeout);
      final responseBody = await utf8.decodeStream(response).timeout(timeout);
      return HttpTransportResponse(
        statusCode: response.statusCode,
        body: responseBody,
      );
    } on SocketException catch (e) {
      throw SyncException('Network unavailable during HTTP POST to $uri',
          cause: e);
    } on HttpException catch (e) {
      throw SyncException('HTTP protocol error during POST to $uri', cause: e);
    } finally {
      client.close(force: true);
    }
  }
}
