import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Deep link scheme — must match AndroidManifest + Info.plist
  static const String _redirectUrl =
      'io.supabase.studydeck://login-callback';
  static const String _resetUrl =
      'io.supabase.studydeck://reset-callback';

  // ─── Email / Password ────────────────────────────────────────────────────

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String username,
  }) async {
    return await _supabase.auth.signUp(
      email: email,
      password: password,
      data: {'username': username},
      emailRedirectTo: kIsWeb ? null : _redirectUrl,
    );
  }

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return await _supabase.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }

  User? getCurrentUser() => _supabase.auth.currentUser;
  bool isLoggedIn() => _supabase.auth.currentUser != null;

  // ─── Google OAuth ────────────────────────────────────────────────────────

  Future<void> signInWithGoogle() async {
    await _supabase.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: kIsWeb ? null : _redirectUrl,
    );
    // Opens browser — app_links catches the callback automatically
  }

  // ─── Apple OAuth ─────────────────────────────────────────────────────────

  Future<void> signInWithApple() async {
    await _supabase.auth.signInWithOAuth(
      OAuthProvider.apple,
      redirectTo: kIsWeb ? null : _redirectUrl,
    );
  }

  // ─── Password Reset ──────────────────────────────────────────────────────

  Future<void> sendPasswordResetEmail(String email) async {
    await _supabase.auth.resetPasswordForEmail(
      email,
      redirectTo: _resetUrl,
    );
  }

  // ─── Resend Verification Email ───────────────────────────────────────────

  Future<void> resendVerificationEmail(String email) async {
    await _supabase.auth.resend(
      type: OtpType.signup,
      email: email,
    );
  }
}