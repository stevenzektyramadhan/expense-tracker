import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Error returned when an API call fails or returns a non-2xx status.
class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.payload,
  });

  final String message;
  final int? statusCode;
  final Map<String, dynamic>? payload;

  @override
  String toString() => message;
}

/// Authenticated HTTP client targeting the Next.js API routes.
///
/// Automatically attaches the current Supabase access token via
/// `Authorization: Bearer <token>`, matching `src/lib/supabaseServer.js`.
class ApiClient {
  ApiClient({
    required this.baseUrl,
    required this.supabaseClient,
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client();

  final String baseUrl;
  final SupabaseClient supabaseClient;
  final http.Client _httpClient;

  static const Duration _timeout = Duration(seconds: 20);

  Future<dynamic> get(
    String path, {
    Map<String, String>? queryParameters,
  }) async {
    final uri = _buildUri(path, queryParameters);
    final headers = _authHeaders();

    try {
      final response = await _httpClient
          .get(uri, headers: headers)
          .timeout(_timeout);
      return _decodeResponse(response);
    } on SocketException {
      throw ApiException(_socketErrorMessage());
    } on TimeoutException {
      throw const ApiException(
        'Koneksi ke server melebihi batas waktu. Coba lagi.',
      );
    }
  }

  Future<dynamic> post(String path, {Object? body}) async {
    return _sendWithBody('POST', path, body: body);
  }

  Future<dynamic> put(String path, {Object? body}) async {
    return _sendWithBody('PUT', path, body: body);
  }

  Future<dynamic> delete(String path, {Object? body}) async {
    return _sendWithBody('DELETE', path, body: body);
  }

  Future<dynamic> postMultipartFile(
    String path, {
    required String fieldName,
    required Uint8List bytes,
    required String filename,
    required MediaType contentType,
  }) async {
    final uri = _buildUri(path);
    final headers = _authHeaders();

    final request = http.MultipartRequest('POST', uri)
      ..headers.addAll(headers)
      ..files.add(
        http.MultipartFile.fromBytes(
          fieldName,
          bytes,
          filename: filename,
          contentType: contentType,
        ),
      );

    try {
      final streamed = await _httpClient.send(request).timeout(_timeout);
      final response = await http.Response.fromStream(streamed);
      return _decodeResponse(response);
    } on SocketException {
      throw ApiException(_socketErrorMessage());
    } on TimeoutException {
      throw const ApiException(
        'Upload melebihi batas waktu. Coba lagi.',
      );
    }
  }

  Future<dynamic> _sendWithBody(
    String method,
    String path, {
    Object? body,
  }) async {
    final uri = _buildUri(path);
    final headers = _authHeaders(isJson: true);
    final encodedBody = body == null ? null : jsonEncode(body);

    try {
      late final http.Response response;
      switch (method) {
        case 'POST':
          response = await _httpClient
              .post(uri, headers: headers, body: encodedBody)
              .timeout(_timeout);
        case 'PUT':
          response = await _httpClient
              .put(uri, headers: headers, body: encodedBody)
              .timeout(_timeout);
        case 'DELETE':
          response = await _httpClient
              .delete(uri, headers: headers, body: encodedBody)
              .timeout(_timeout);
        default:
          throw ArgumentError('Unsupported HTTP method: $method');
      }
      return _decodeResponse(response);
    } on SocketException {
      throw ApiException(_socketErrorMessage());
    } on TimeoutException {
      throw const ApiException(
        'Koneksi ke server melebihi batas waktu. Coba lagi.',
      );
    }
  }

  String _socketErrorMessage() {
    if (kReleaseMode) {
      return 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.';
    }
    return 'Tidak dapat terhubung ke server ($baseUrl). Pastikan backend Next.js berjalan.';
  }

  Uri _buildUri(String path, [Map<String, String>? queryParameters]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$baseUrl$normalizedPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return uri;
    }
    return uri.replace(queryParameters: queryParameters);
  }

  Map<String, String> _authHeaders({bool isJson = false}) {
    final token = supabaseClient.auth.currentSession?.accessToken;
    if (token == null || token.isEmpty) {
      throw const ApiException(
        'Sesi login tidak ditemukan. Silakan login ulang.',
        statusCode: 401,
      );
    }

    return {
      'Authorization': 'Bearer $token',
      'Accept': 'application/json',
      if (isJson) 'Content-Type': 'application/json',
    };
  }

  dynamic _decodeResponse(http.Response response) {
    final bodyText = response.body.trim();
    dynamic decoded;
    if (bodyText.isNotEmpty) {
      try {
        decoded = jsonDecode(bodyText);
      } on FormatException {
        decoded = bodyText;
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    String message = 'Terjadi kesalahan server (${response.statusCode}).';
    Map<String, dynamic>? payload;
    if (decoded is Map<String, dynamic>) {
      payload = decoded;
      if (decoded['error'] is String) {
        message = decoded['error'] as String;
      }
    } else if (response.statusCode == 401) {
      message = 'Sesi login tidak valid atau kedaluwarsa. Silakan login ulang.';
    }

    throw ApiException(
      message,
      statusCode: response.statusCode,
      payload: payload,
    );
  }
}
