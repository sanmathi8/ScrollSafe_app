import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiClient {
  // ── URL Configuration ──────────────────────────────────────────────────────
  // Set USE_LOCAL to true when running backend on your PC via USB/same-WiFi.
  // Set USE_LOCAL to false (and update TUNNEL_URL) when using localtunnel.
  static const bool _useLocal = true;
  static const String _localUrl  = 'http://192.168.43.91:8000';   // Your PC's direct IP
  static const String _tunnelUrl = 'https://scrollsafe-sharmila.loca.lt'; // localtunnel fallback

  static String get baseUrl => _useLocal ? _localUrl : _tunnelUrl;

  // Default timeout for all requests
  static const Duration _timeout = Duration(seconds: 20);

  static Future<Map<String, String>> _getHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');

    final Map<String, String> headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'User-Agent': 'ScrollSafe-Mobile-App',  // Identify the app to the tunnel
      'Bypass-Tunnel-Reminder': 'true',      // Bypass localtunnel warning page
      'ngrok-skip-browser-warning': 'true',  // Bypass ngrok warning page
    };

    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    return headers;
  }

  static Future<http.Response> post(
      String endpoint, Map<String, dynamic> body) async {
    final url = Uri.parse('$baseUrl$endpoint');
    final headers = await _getHeaders();
    return await http
        .post(url, headers: headers, body: jsonEncode(body))
        .timeout(_timeout);
  }

  static Future<http.Response> get(String endpoint) async {
    final url = Uri.parse('$baseUrl$endpoint');
    final headers = await _getHeaders();
    return await http.get(url, headers: headers).timeout(_timeout);
  }

  static Future<http.Response> postMultipart(
      String endpoint, Map<String, String> fields) async {
    final url = Uri.parse('$baseUrl$endpoint');
    final headers = await _getHeaders();

    final request = http.MultipartRequest('POST', url);
    request.headers.addAll(headers);
    request.fields.addAll(fields);

    final streamedResponse =
        await request.send().timeout(_timeout);
    return await http.Response.fromStream(streamedResponse);
  }
}
