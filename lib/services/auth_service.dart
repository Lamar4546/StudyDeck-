import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  static const String _redirectUrl = 'io.supabase.studydeck://login-callback';
  static const String _resetUrl = 'io.supabase.studydeck://reset-callback';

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

  // ─── Google / Apple OAuth ─────────────────────────────────────────────────

  Future<void> signInWithGoogle() async {
    await _supabase.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: kIsWeb ? null : _redirectUrl,
    );
  }

  Future<void> signInWithApple() async {
    await _supabase.auth.signInWithOAuth(
      OAuthProvider.apple,
      redirectTo: kIsWeb ? null : _redirectUrl,
    );
  }

  // ─── Password Reset ───────────────────────────────────────────────────────

  Future<void> sendPasswordResetEmail(String email) async {
    await _supabase.auth.resetPasswordForEmail(email, redirectTo: _resetUrl);
  }

  Future<void> resendVerificationEmail(String email) async {
    await _supabase.auth.resend(type: OtpType.signup, email: email);
  }

  // ─── MFA / TOTP ───────────────────────────────────────────────────────────

  /// Call this to start MFA enrollment.
  /// Returns a URI you pass to QrImageView, and a factorId you save for later.
  Future<({String qrUri, String factorId})> enrollMfa() async {
    final response = await _supabase.auth.mfa.enroll(
      issuer: 'StudyDeck',
      factorType: FactorType.totp,
    );

    final qrCode = response.totp?.qrCode;
    if (qrCode == null) {
      throw Exception('Failed to generate QR code');
    }

    return (
    qrUri: qrCode,
    factorId: response.id,
    );
  }
  /// After the user scans the QR and enters their first code, call this to
  /// confirm enrollment. Throws if the code is wrong.
  Future<void> verifyMfaEnrollment({
    required String factorId,
    required String code,
  }) async {
    final challenge = await _supabase.auth.mfa.challenge(factorId: factorId);
    await _supabase.auth.mfa.verify(
      factorId: factorId,
      challengeId: challenge.id,
      code: code,
    );
  }

  /// Call this after signIn() when the user has MFA enabled.
  /// Returns a challengeId you pass to completeMfaSignIn().
  Future<String> startMfaSignIn(String factorId) async {
    final challenge = await _supabase.auth.mfa.challenge(factorId: factorId);
    return challenge.id;
  }

  /// Complete the MFA sign-in by verifying the TOTP code.
  Future<void> completeMfaSignIn({
    required String factorId,
    required String challengeId,
    required String code,
  }) async {
    await _supabase.auth.mfa.verify(
      factorId: factorId,
      challengeId: challengeId,
      code: code,
    );
  }

  /// Check if the current user has MFA enabled and get their factorId.
  Future<String?> getMfaFactorId() async {
    final factors = await _supabase.auth.mfa.listFactors();
    final totpFactors = factors.totp;
    if (totpFactors.isEmpty) return null;
    return totpFactors.first.id;
  }

  /// Check if the current session is fully MFA-verified.
  Future<bool> isMfaVerified() async {
    final level = await _supabase.auth.mfa.getAuthenticatorAssuranceLevel();
    return level.currentLevel == AuthenticatorAssuranceLevels.aal2;
  }

  /// Remove MFA from the user's account.
  Future<void> unenrollMfa(String factorId) async {
    await _supabase.auth.mfa.unenroll(factorId);
  }
}