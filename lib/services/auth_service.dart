import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/foundation.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  // GoogleSignIn 7.x: Use the singleton instance
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  AuthService() {
    _googleSignIn.initialize();
  }

  // Check if user is logged in
  Future<bool> isLoggedIn() async {
    return _auth.currentUser != null;
  }

  // Register with Email/Password
  Future<String?> register(String name, String email, String password) async {
    try {
      final UserCredential credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      
      if (credential.user != null) {
        await credential.user!.updateDisplayName(name);
        return null; // success
      }
      return 'Registration failed. Please try again.';
    } on FirebaseAuthException catch (e) {
      if (e.code == 'weak-password') {
        return 'The password provided is too weak.';
      } else if (e.code == 'email-already-in-use') {
        return 'An account already exists for that email.';
      }
      return e.message ?? 'Registration failed.';
    } catch (e) {
      return 'Unexpected error: ${e.toString()}';
    }
  }

  // Sign in with Email/Password
  Future<String?> signInWithEmail(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return null; // success
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found') {
        return 'No user found for that email.';
      } else if (e.code == 'wrong-password') {
        return 'Incorrect password.';
      } else if (e.code == 'invalid-credential') {
        return 'Invalid email or password.';
      }
      return e.message ?? 'Login failed.';
    } catch (e) {
      return 'Unexpected error: ${e.toString()}';
    }
  }

  // Google Sign-In
  Future<String?> signInWithGoogle() async {
    try {
      // Google Sign-In 7.x: authenticate() replaces signIn()
      final GoogleSignInAccount? googleUser = await _googleSignIn.authenticate();
      
      // null = user closed the picker without selecting (silent cancel)
      if (googleUser == null) return null;

      // Get ID Token (Standard Authentication)
      final GoogleSignInAuthentication googleAuth = googleUser.authentication;
      final String? idToken = googleAuth.idToken;
      
      // Get Access Token (V7 Authorization Client)
      final clientAuth = await googleUser.authorizationClient.authorizeScopes([]);
      final String? accessToken = clientAuth.accessToken;
      
      if (idToken == null || accessToken == null) {
        return 'Failed to retrieve authentication tokens from Google. Please try again.';
      }

      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: accessToken,
        idToken: idToken,
      );

      await _auth.signInWithCredential(credential);
      return null; // success
    } on GoogleSignInException catch (e) {
      // User explicitly cancelled the sign-in flow — treat as silent dismiss
      if (e.code == GoogleSignInExceptionCode.canceled) {
        debugPrint('[Auth] Google Sign-In cancelled by user.');
        return null; // no error to show
      }
      debugPrint('[Auth] GoogleSignInException: ${e.code} — ${e.description}');
      return 'Google Sign-In failed: ${e.description ?? e.code.toString()}';
    } on FirebaseAuthException catch (e) {
      if (e.code == 'network-request-failed') {
        return 'Network error. Please check your internet connection.';
      } else if (e.code == 'account-exists-with-different-credential') {
        return 'An account already exists for this email with a different login method.';
      }
      return e.message ?? 'Google Sign-In failed.';
    } catch (e) {
      final errStr = e.toString();
      debugPrint('[Auth] Unexpected Google error: $errStr');
      if (errStr.contains('16:') || errStr.contains('DEVELOPER_ERROR')) {
        return 'Configuration error: Please verify SHA-1 fingerprint in Firebase Console.';
      } else if (errStr.contains('7:') || errStr.contains('NETWORK_ERROR')) {
        return 'Network error: Cannot reach Google servers.';
      } else if (errStr.contains('12500')) {
        return 'Google Sign-In Error: Please update Google Play Services.';
      }
      return 'Unexpected error during Google authentication: $errStr';
    }
  }

  // Phone Authentication functionality is currently disabled to avoid billing/quota issues.
  // Use Email/Password registration as the primary fallback.

  // Forgot Password
  Future<bool> forgotPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
      return true;
    } catch (e) {
      return false;
    }
  }

  // Change Password
  Future<String?> changePassword(String currentPassword, String newPassword) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return 'No user logged in.';

      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      );

      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);
      return null; // success
    } on FirebaseAuthException catch (e) {
      return e.message ?? 'Password change failed.';
    } catch (e) {
      return 'Unexpected error: ${e.toString()}';
    }
  }

  // Sign out
  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
      await _auth.signOut();
    } catch (e) {
      print('Sign out error: $e');
    }
  }

  // Get current user details
  Map<String, String?> getUserProfile() {
    final user = _auth.currentUser;
    return {
      'name': user?.displayName,
      'email': user?.email,
      'phone': user?.phoneNumber,
      'photoUrl': user?.photoURL,
    };
  }

  // Get current user as a Map for monitoring sync
  Future<Map<String, dynamic>?> getCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    return {
      'id': user.uid,
      'email': user.email,
    };
  }
}
