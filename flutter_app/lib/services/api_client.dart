import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}

class ApiClient {
  static const _tokenKey = 'token';

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  static Future<void> clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }

  static Future<Map<String, String>> _headers() async {
    final token = await getToken();
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  static ApiException _timeoutError(String path) => ApiException(
      'Server tidak merespons ($path). Coba restart php artisan serve.');

  // GET dengan batas waktu 4 detik dan coba ulang sampai 3 kali
  static Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    final uri = Uri.parse('$baseUrl$path').replace(
      queryParameters: query?.map((k, v) => MapEntry(k, v.toString())),
    );
    const attempts = 3;
    for (var i = 1; i <= attempts; i++) {
      try {
        final res = await http
            .get(uri, headers: await _headers())
            .timeout(const Duration(seconds: 4));
        return _handle(res);
      } on TimeoutException {
        if (i == attempts) throw _timeoutError(path);
      }
    }
  }

  static Future<dynamic> post(String path, Map<String, dynamic> body) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl$path'),
            headers: await _headers(),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));
      return _handle(res);
    } on TimeoutException {
      throw _timeoutError(path);
    }
  }

  static Future<dynamic> put(String path, Map<String, dynamic> body) async {
    try {
      final res = await http
          .put(
            Uri.parse('$baseUrl$path'),
            headers: await _headers(),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));
      return _handle(res);
    } on TimeoutException {
      throw _timeoutError(path);
    }
  }

  static Future<dynamic> delete(String path) async {
    try {
      final res = await http
          .delete(Uri.parse('$baseUrl$path'), headers: await _headers())
          .timeout(const Duration(seconds: 15));
      return _handle(res);
    } on TimeoutException {
      throw _timeoutError(path);
    }
  }

  // Kirim form beserta file (foto)
  static Future<dynamic> postMultipart(
    String path,
    Map<String, String> fields,
    List<http.MultipartFile> files,
  ) async {
    final token = await getToken();
    final request = http.MultipartRequest('POST', Uri.parse('$baseUrl$path'))
      ..headers['Accept'] = 'application/json'
      ..fields.addAll(fields)
      ..files.addAll(files);
    if (token != null) request.headers['Authorization'] = 'Bearer $token';

    try {
      final streamed =
          await request.send().timeout(const Duration(seconds: 60));
      final res = await http.Response.fromStream(streamed);
      return _handle(res);
    } on TimeoutException {
      throw ApiException('Unggah terlalu lama. Coba kecilkan ukuran foto.');
    }
  }

  static dynamic _handle(http.Response res) {
    dynamic data;
    try {
      data = jsonDecode(res.body);
    } catch (_) {
      data = null;
    }

    if (res.statusCode >= 200 && res.statusCode < 300) return data;

    String message = 'Terjadi kesalahan (${res.statusCode})';
    if (data is Map) {
      final errors = data['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final first = errors.values.first;
        message = (first is List && first.isNotEmpty)
            ? first.first.toString()
            : first.toString();
      } else if (data['message'] != null) {
        message = data['message'].toString();
      }
    }
    throw ApiException(message, res.statusCode);
  }
}