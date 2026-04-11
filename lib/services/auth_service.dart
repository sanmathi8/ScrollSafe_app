import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_client.dart';

class AuthService {
  // Check if user is logged in (token must exist AND be non-empty)
  Future<bool> isLoggedIn() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      return token != null && token.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  // Register with API
  Future<String?> register(String name, String email, String password) async {
    // Basic client-side validation
    if (!email.contains('@') || !email.contains('.')) {
      return 'Please enter a valid email address.';
    }
    if (password.length < 6) {
      return 'Password must be at least 6 characters.';
    }

    try {
      final response = await ApiClient.post('/register', {
        'name': name,
        'email': email,
        'password': password,
      }); // timeout is handled inside ApiClient

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        final token = data['access_token'];
        if (token != null && token.toString().isNotEmpty) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('auth_token', token.toString());
          return null; // success
        }
        return 'Invalid response from server. Please try again.';
      } else if (response.statusCode == 400) {
        try {
          final data = jsonDecode(response.body);
          final detail = data['detail']?.toString() ?? '';
          if (detail.toLowerCase().contains('already registered')) {
            return 'An account with this email already exists. Please log in.';
          }
          return detail.isNotEmpty ? detail : 'Registration failed. Please check your details.';
        } catch (_) {}
        return 'Registration failed. That email may already be in use.';
      } else if (response.statusCode == 503 || response.statusCode == 502) {
        return 'Server is unreachable. Please run start_server.py and try again.';
      } else {
        try {
          final data = jsonDecode(response.body);
          if (data['detail'] != null) return data['detail'].toString();
        } catch (_) {}
        return 'Registration failed (Code: ${response.statusCode}). Please try again.';
      }
    } on SocketException {
      return 'No internet connection. Check your network and try again.';
    } on TimeoutException {
      return 'Connection timed out. Is the server running? Run start_server.py.';
    } catch (e) {
      return 'Unexpected error: ${e.toString()}';
    }
  }

  // Sign in with API
  Future<String?> signInWithEmail(String email, String password) async {
    // Basic client-side validation
    if (email.trim().isEmpty || password.isEmpty) {
      return 'Email and password cannot be empty.';
    }
    if (!email.contains('@') || !email.contains('.')) {
      return 'Please enter a valid email address.';
    }

    try {
      final response = await ApiClient.post('/auth/login', {
        'email': email.trim(),
        'password': password,
      }); // timeout is handled inside ApiClient

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final token = data['access_token'];
        if (token != null && token.toString().isNotEmpty) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('auth_token', token.toString());
          return null; // success
        }
        return 'Invalid response from server. Please try again.';
      } else if (response.statusCode == 401) {
        return 'Incorrect email or password. Please try again.';
      } else if (response.statusCode == 503 || response.statusCode == 502) {
        return 'Server is unreachable. Please run start_server.py and try again.';
      } else {
        try {
          final data = jsonDecode(response.body);
          if (data['detail'] != null) return data['detail'].toString();
        } catch (_) {}
        return 'Login failed (Code: ${response.statusCode}). Please try again.';
      }
    } on SocketException {
      return 'No internet connection. Check your network and try again.';
    } on TimeoutException {
      return 'Connection timed out. Is the server running? Run start_server.py.';
    } catch (e) {
      return 'Unexpected error: ${e.toString()}';
    }
  }

  // Forgot Password
  Future<bool> forgotPassword(String email) async {
    if (!email.contains('@') || !email.contains('.')) return false;
    try {
      final response = await ApiClient.post('/auth/forgot-password', {
        'email': email.trim(),
      }); // timeout handled inside ApiClient

      // The backend always returns 200 for security (doesn't reveal if email exists)
      return response.statusCode == 200;
    } on SocketException {
      return false;
    } on TimeoutException {
      return false;
    } catch (e) {
      return false;
    }
  }

  // Sign out
  Future<void> signOut() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_token');
    } catch (e) {
      print('Sign out error: $e');
    }
  }
}
