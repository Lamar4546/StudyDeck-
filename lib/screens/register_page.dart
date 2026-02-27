import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/auth_service.dart';
import 'onboarding_page.dart';
import 'login_page.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final AuthService _authService = AuthService();
  final _usernameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _isLoading = false;
  bool _isGoogleLoading = false;
  bool _isAppleLoading = false;
  bool _obscurePass = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _usernameCtrl.dispose(); _emailCtrl.dispose();
    _passwordCtrl.dispose(); _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    if (_usernameCtrl.text.isEmpty || _emailCtrl.text.isEmpty ||
        _passwordCtrl.text.isEmpty || _confirmCtrl.text.isEmpty) {
      _msg('Please fill in all fields', err: true); return;
    }
    if (_passwordCtrl.text != _confirmCtrl.text) {
      _msg('Passwords do not match', err: true); return;
    }
    if (_passwordCtrl.text.length < 6) {
      _msg('Password must be at least 6 characters', err: true); return;
    }
    setState(() => _isLoading = true);
    try {
      final res = await _authService.signUp(
        email: _emailCtrl.text.trim(),
        password: _passwordCtrl.text.trim(),
        username: _usernameCtrl.text.trim(),
      );
      if (res.user != null && mounted) {
        if (res.session == null) {
          _showVerifyDialog(_emailCtrl.text.trim());
        } else {
          Navigator.pushReplacement(context,
              MaterialPageRoute(builder: (_) => const OnboardingPage()));
        }
      }
    } on AuthException catch (e) {
      _msg(_friendlyError(e.message), err: true);
    } catch (e) {
      _msg('Sign up failed. Please try again.', err: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _googleSignUp() async {
    setState(() => _isGoogleLoading = true);
    try {
      await _authService.signInWithGoogle();
      // AuthGate handles redirect after browser callback
    } catch (e) {
      if (mounted) _msg('Google sign-up failed. Please try again.', err: true);
    } finally {
      if (mounted) setState(() => _isGoogleLoading = false);
    }
  }

  Future<void> _appleSignUp() async {
    setState(() => _isAppleLoading = true);
    try {
      await _authService.signInWithApple();
    } catch (e) {
      if (mounted) _msg('Apple sign-up failed. Please try again.', err: true);
    } finally {
      if (mounted) setState(() => _isAppleLoading = false);
    }
  }

  void _showVerifyDialog(String email) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Almost there! 📬', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text('We sent a verification link to $email.\n\nCheck your inbox and click the link to activate your account.'),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6584)),
            onPressed: () { Navigator.pop(context); Navigator.pop(context); },
            child: const Text('Go to Login'),
          ),
        ],
      ),
    );
  }

  String _friendlyError(String message) {
    final m = message.toLowerCase();
    if (m.contains('already registered') || m.contains('already exists')) return 'An account with this email already exists';
    if (m.contains('invalid email')) return 'Please enter a valid email address';
    if (m.contains('weak password')) return 'Please choose a stronger password';
    if (m.contains('rate limit') || m.contains('too many')) return 'Too many attempts. Please wait a moment';
    return message;
  }

  void _msg(String m, {bool err = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(m),
      backgroundColor: err ? const Color(0xFFFF6584) : const Color(0xFF4ECDC4),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FB),
      appBar: AppBar(
        backgroundColor: Colors.transparent, elevation: 0,
        leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Color(0xFF2D3142)),
            onPressed: () => Navigator.pop(context)),
      ),
      body: SafeArea(child: Center(child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          // Logo
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFFF6584), Color(0xFFFF8FA3)], begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [BoxShadow(color: const Color(0xFFFF6584).withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 10))],
            ),
            child: const Icon(Icons.person_add_rounded, size: 64, color: Colors.white),
          ),
          const SizedBox(height: 40),

          // Header
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 4))]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Create Account 🚀', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF2D3142))),
              const SizedBox(height: 8),
              Text('Join StudyDeck and start learning smarter', style: TextStyle(fontSize: 14, color: Colors.grey[600])),
            ]),
          ),
          const SizedBox(height: 24),

          // Form card
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 4))]),
            child: Column(children: [
              _field(_usernameCtrl, 'Username', Icons.person_outline),
              const SizedBox(height: 16),
              _field(_emailCtrl, 'Email', Icons.email_outlined, keyboard: TextInputType.emailAddress),
              const SizedBox(height: 16),
              _field(_passwordCtrl, 'Password', Icons.lock_outline, obscure: _obscurePass, toggle: () => setState(() => _obscurePass = !_obscurePass)),
              const SizedBox(height: 16),
              _field(_confirmCtrl, 'Confirm Password', Icons.lock_outline, obscure: _obscureConfirm, toggle: () => setState(() => _obscureConfirm = !_obscureConfirm)),
              const SizedBox(height: 24),

              // Sign Up button
              SizedBox(width: double.infinity, height: 56, child: ElevatedButton(
                onPressed: _isLoading ? null : _signUp,
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6584), foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 0),
                child: _isLoading
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('Create Account', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              )),

              const SizedBox(height: 24),

              // OR divider
              Row(children: [
                Expanded(child: Divider(color: Colors.grey[300], thickness: 1)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text('OR', style: TextStyle(color: Colors.grey[600], fontSize: 12, fontWeight: FontWeight.w600)),
                ),
                Expanded(child: Divider(color: Colors.grey[300], thickness: 1)),
              ]),

              const SizedBox(height: 24),

              // Google
              _socialBtn(label: 'Sign up with Google', icon: Icons.g_mobiledata_rounded, isLoading: _isGoogleLoading, onTap: _googleSignUp),
              const SizedBox(height: 12),
              // Apple
              _socialBtn(label: 'Sign up with Apple', icon: Icons.apple, isLoading: _isAppleLoading, onTap: _appleSignUp),

              const SizedBox(height: 16),
              Text('By signing up, you agree to our Terms & Conditions',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.grey[600])),
            ]),
          ),

          const SizedBox(height: 24),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('Already have an account?', style: TextStyle(color: Colors.grey[700], fontSize: 14)),
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Sign In', style: TextStyle(color: Color(0xFFFF6584), fontWeight: FontWeight.bold, fontSize: 14))),
          ]),
        ]),
      ))),
    );
  }

  Widget _field(TextEditingController ctrl, String hint, IconData icon,
      {bool obscure = false, VoidCallback? toggle, TextInputType keyboard = TextInputType.text}) {
    return Container(
      decoration: BoxDecoration(color: const Color(0xFFF7F7FB), borderRadius: BorderRadius.circular(12)),
      child: TextField(
        controller: ctrl, obscureText: obscure, keyboardType: keyboard,
        decoration: InputDecoration(
          hintText: hint, hintStyle: TextStyle(color: Colors.grey[500]),
          prefixIcon: Padding(padding: const EdgeInsets.all(12), child: Icon(icon, color: const Color(0xFFFF6584), size: 20)),
          suffixIcon: toggle != null ? IconButton(
              icon: Icon(obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: Colors.grey[600], size: 20),
              onPressed: toggle) : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
      ),
    );
  }

  Widget _socialBtn({required String label, required IconData icon, required bool isLoading, required VoidCallback onTap}) {
    return SizedBox(width: double.infinity, height: 52, child: OutlinedButton.icon(
      onPressed: isLoading ? null : onTap,
      icon: isLoading
          ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF2D3142)))
          : Icon(icon, color: const Color(0xFF2D3142), size: 24),
      label: Text(label, style: const TextStyle(color: Color(0xFF2D3142), fontWeight: FontWeight.w600, fontSize: 14)),
      style: OutlinedButton.styleFrom(
        side: BorderSide(color: Colors.grey.shade300),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor: const Color(0xFFF7F7FB),
      ),
    ));
  }
}