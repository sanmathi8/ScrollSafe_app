import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_client.dart';

class AuthService {
  // Check if user is logged in
  Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey('auth_token');
  }

  // Register with API
  Future<bool> register(String name, String email, String password) async {
    try {
      final response = await ApiClient.post('/register', {
        'name': name,
        'email': email,
        'password': password,
      });

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final token = data['access_token'];
        if (token != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('auth_token', token);
          return true;
        }
      } else {
        print('Registration error: ${response.body}');
      }
      return false;
    } catch (e) {
      print('Registration exception: $e');
      return false;
    }
  }

  // Sign in with API
  Future<bool> signInWithEmail(String email, String password) async {
    try {
      final response = await ApiClient.post('/auth/login', {
        'email': email,
        'password': password,
      });

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final token = data['access_token'];
        if (token != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('auth_token', token);
          return true;
        }
      } else {
        print('Login error: ${response.body}');
      }
      return false;
    } catch (e) {
      print('Sign in exception: $e');
      return false;
    }
  }

  // Forgot Password
  Future<bool> forgotPassword(String email) async {
    try {
      final response = await ApiClient.post('/auth/forgot-password', {
        'email': email,
      });

      if (response.statusCode == 200) {
        return true;
      } else {
        print('Forgot password error: ${response.body}');
      }
      return false;
    } catch (e) {
      print('Forgot password exception: $e');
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
