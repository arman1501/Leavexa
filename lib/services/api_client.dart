import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  /// 0 means the server could not be reached.
  final int statusCode;
  final String message;

  const ApiException(this.statusCode, this.message);

  bool get isNetworkError => statusCode == 0;

  @override
  String toString() => message;
}

/// Every call to the Node.js backend goes through this class.
class ApiClient {
  static const _customUrl = String.fromEnvironment('API_URL');

  final http.Client _http;
  final Future<String?> Function() _getToken;

  ApiClient({http.Client? httpClient, Future<String?> Function()? getToken})
    : _http = httpClient ?? sharedClient,
      _getToken = getToken ?? sharedToken;

  // One connection for the whole app. Tests replace these two
  static http.Client sharedClient = http.Client();
  static Future<String?> Function() sharedToken = () async =>
      FirebaseAuth.instance.currentUser?.getIdToken();

  static String get baseUrl {
    if (_customUrl.isNotEmpty) return _customUrl;
    // The Android emulator reaches the computer through 10.0.2.2
    final host = defaultTargetPlatform == TargetPlatform.android
        ? '10.0.2.2'
        : 'localhost';
    return 'http://$host:3000/api';
  }

  Future<dynamic> get(String path) => _send('GET', path);

  Future<dynamic> post(String path, Map<String, dynamic> body) =>
      _send('POST', path, body);

  Future<dynamic> put(String path, Map<String, dynamic> body) =>
      _send('PUT', path, body);

  Future<dynamic> patch(String path, [Map<String, dynamic>? body]) =>
      _send('PATCH', path, body);

  Future<dynamic> delete(String path, [Map<String, dynamic>? body]) =>
      _send('DELETE', path, body);

  /// Downloads a private file, such as a leave document.
  Future<Uint8List> download(String path) async {
    final response = await _call('GET', path);
    if (response.statusCode >= 400) throw _error(response);
    return response.bodyBytes;
  }

  /// '/uploads/photos/1.png' becomes a full address on the server.
  static String fileUrl(String path) =>
      Uri.parse(baseUrl).resolve(path).toString();

  Future<dynamic> _send(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final response = await _call(method, path, body);
    if (response.statusCode >= 400) throw _error(response);
    return (jsonDecode(response.body) as Map<String, dynamic>)['data'];
  }

  Future<http.Response> _call(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    try {
      final token = await _getToken();
      final request = http.Request(method, Uri.parse('$baseUrl$path'))
        ..headers['Content-Type'] = 'application/json';
      if (token != null) request.headers['Authorization'] = 'Bearer $token';
      if (body != null) request.body = jsonEncode(body);

      // A request with a file needs more time
      final hasFile = request.bodyBytes.length > 100000;
      return await _http
          .send(request)
          .then(http.Response.fromStream)
          .timeout(Duration(seconds: hasFile ? 90 : 15));
    } catch (_) {
      throw const ApiException(
        0,
        'Unable to connect. Check your internet and try again.',
      );
    }
  }

  ApiException _error(http.Response response) {
    var message = 'Something went wrong. Please try again.';
    try {
      message = (jsonDecode(response.body) as Map)['error'] as String;
    } catch (_) {
      // The answer did not come from our backend
    }
    return ApiException(response.statusCode, message);
  }
}
