import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http; // ignore: depend_on_referenced_packages
import 'package:firebase_app_check/firebase_app_check.dart';

/// Shared HTTP client wrapper for Firebase AI (Gemini) calls that reuses a persistent
/// keep-alive HTTP connection, caches the Firebase App Check token (`X-Firebase-AppCheck`)
/// in memory, and automatically retries once with a force-refreshed standard token and once
/// with a limited-use token if HTTP 401 is returned.
class AppCheckHttpClient extends http.BaseClient {
  // Single shared persistent HTTP client so repeated Gemini requests reuse warm
  // TCP/TLS connections instead of paying a fresh handshake on every scan.
  static final http.Client _sharedInner = http.Client();

  // Short-lived in-memory cache of the standard 1-hour App Check token so scans
  // don't wait on platform-channel token lookups when already warm.
  static String? _cachedToken;
  static DateTime? _cachedTokenAt;
  static Future<String?>? _inFlightTokenFetch;
  static const Duration _cacheTtl = Duration(minutes: 45);

  final String? overrideAppCheckToken;
  final String debugLabel;

  AppCheckHttpClient({
    this.overrideAppCheckToken,
    this.debugLabel = 'FirebaseAI',
  });

  /// Pre-warms and returns a cached App Check token. Safe to call while the camera
  /// or gallery picker is open so the token is ready immediately after capture.
  static Future<String?> getWarmToken() {
    final cached = _cachedToken;
    final cachedAt = _cachedTokenAt;
    if (cached != null &&
        cached.isNotEmpty &&
        cachedAt != null &&
        DateTime.now().difference(cachedAt) < _cacheTtl) {
      return Future.value(cached);
    }

    final existing = _inFlightTokenFetch;
    if (existing != null) return existing;

    final future = FirebaseAppCheck.instance
        .getToken(false)
        .then((token) {
          if (token != null && token.isNotEmpty) {
            _cachedToken = token;
            _cachedTokenAt = DateTime.now();
          }
          return token;
        })
        .catchError((Object err) {
          debugPrint('AppCheck warm token error: $err');
          return null;
        })
        .whenComplete(() {
          _inFlightTokenFetch = null;
        });

    _inFlightTokenFetch = future;
    return future;
  }

  http.Request _cloneRequest(http.BaseRequest original, List<int> bodyBytes) {
    final copy = http.Request(original.method, original.url)
      ..followRedirects = original.followRedirects
      ..maxRedirects = original.maxRedirects
      ..persistentConnection = original.persistentConnection
      ..headers.addAll(original.headers)
      ..bodyBytes = bodyBytes;
    return copy;
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final bodyBytes = await request.finalize().toBytes();

    final effectiveToken =
        (overrideAppCheckToken != null && overrideAppCheckToken!.isNotEmpty)
        ? overrideAppCheckToken!
        : _cachedToken;
    if (effectiveToken != null && effectiveToken.isNotEmpty) {
      request.headers['X-Firebase-AppCheck'] = effectiveToken;
    }

    var reqToSend = _cloneRequest(request, bodyBytes);
    var streamed = await _sharedInner.send(reqToSend);
    var bytes = await streamed.stream.toBytes();

    if (streamed.statusCode == 401) {
      _cachedToken = null;
      _cachedTokenAt = null;
      for (final fetchToken in <Future<String?> Function()>[
        () => FirebaseAppCheck.instance.getToken(true),
        () => FirebaseAppCheck.instance.getLimitedUseToken(),
      ]) {
        try {
          final fallbackToken = await fetchToken();
          if (fallbackToken != null && fallbackToken.isNotEmpty) {
            final retryReq = _cloneRequest(request, bodyBytes);
            retryReq.headers['X-Firebase-AppCheck'] = fallbackToken;
            streamed = await _sharedInner.send(retryReq);
            bytes = await streamed.stream.toBytes();
            if (streamed.statusCode != 401) {
              _cachedToken = fallbackToken;
              _cachedTokenAt = DateTime.now();
              break;
            }
          }
        } catch (e) {
          debugPrint('$debugLabel AppCheck fallback token fetch failed: $e');
        }
      }
    }

    if (streamed.statusCode != 200) {
      debugPrint(
        '$debugLabel HTTP (${streamed.statusCode}): ${utf8.decode(bytes, allowMalformed: true)}',
      );
    }

    return http.StreamedResponse(
      Stream.value(bytes),
      streamed.statusCode,
      contentLength: bytes.length,
      request: streamed.request,
      headers: streamed.headers,
      isRedirect: streamed.isRedirect,
      persistentConnection: streamed.persistentConnection,
      reasonPhrase: streamed.reasonPhrase,
    );
  }

  @override
  void close() {
    // Keep _sharedInner alive across requests for connection reuse.
  }
}
