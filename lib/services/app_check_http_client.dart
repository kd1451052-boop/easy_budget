import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http; // ignore: depend_on_referenced_packages
import 'package:firebase_app_check/firebase_app_check.dart';

/// Shared HTTP client wrapper for Firebase AI (Gemini) calls that attaches the cached
/// Firebase App Check token (`X-Firebase-AppCheck`) and automatically retries once
/// with a force-refreshed standard token and once with a limited-use token if HTTP 401 is returned.
class AppCheckHttpClient extends http.BaseClient {
  final http.Client _inner = http.Client();
  final String? overrideAppCheckToken;
  final String debugLabel;

  AppCheckHttpClient({
    this.overrideAppCheckToken,
    this.debugLabel = 'FirebaseAI',
  });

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

    if (overrideAppCheckToken != null && overrideAppCheckToken!.isNotEmpty) {
      request.headers['X-Firebase-AppCheck'] = overrideAppCheckToken!;
    }

    var reqToSend = _cloneRequest(request, bodyBytes);
    var streamed = await _inner.send(reqToSend);
    var bytes = await streamed.stream.toBytes();

    if (streamed.statusCode == 401) {
      for (final fetchToken in <Future<String?> Function()>[
        () => FirebaseAppCheck.instance.getToken(true),
        () => FirebaseAppCheck.instance.getLimitedUseToken(),
      ]) {
        try {
          final fallbackToken = await fetchToken();
          if (fallbackToken != null && fallbackToken.isNotEmpty) {
            final retryReq = _cloneRequest(request, bodyBytes);
            retryReq.headers['X-Firebase-AppCheck'] = fallbackToken;
            streamed = await _inner.send(retryReq);
            bytes = await streamed.stream.toBytes();
            if (streamed.statusCode != 401) break;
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
}
