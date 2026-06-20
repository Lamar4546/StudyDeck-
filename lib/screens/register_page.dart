import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/auth_service.dart';
import '../models/colors.dart';
import 'onboarding_page.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _auth = AuthService();
  final _usernameCtrl  = TextEditingController();
  final _emailCtrl     = TextEditingController();
  final _passwordCtrl  = TextEditingController();
  final _confirmCtrl   = TextEditingController();

  bool _isLoading       = false;
  bool _isGoogleLoading = false;
  bool _isAppleLoading  = false;
  bool _obscurePass     = true;
  bool _obscureConfirm  = true;

  // Tracks whether we detected an existing account and switched to sign-in mode
  bool _signingInExisting = false;

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  // ─── Sign Up ──────────────────────────────────────────────────────────────

  Future<void> _signUp() async {
    final username = _usernameCtrl.text.trim();
    final email    = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    final confirm  = _confirmCtrl.text;

    if (username.isEmpty || email.isEmpty ||
        password.isEmpty || confirm.isEmpty) {
      _msg('Please fill in all fields', err: true); return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      _msg('Please enter a valid email address', err: true); return;
    }
    if (password != confirm) {
      _msg('Passwords do not match', err: true); return;
    }
    if (password.length < 8) {
      _msg('Password must be at least 8 characters', err: true); return;
    }
    if (!password.contains(RegExp(r'[0-9]'))) {
      _msg('Password must contain at least one number', err: true); return;
    }

    setState(() => _isLoading = true);
    try {
      final res = await _auth.signUp(
        email: email,
        password: password,
        username: username,
      );

      if (!mounted) return;

      if (res.user != null) {
        if (res.session == null) {
          // Email confirmation required
          _showVerifyDialog(email);
        } else {
          // Signed up and logged in — go to onboarding
          Navigator.pushReplacement(context,
              MaterialPageRoute(builder: (_) => const OnboardingPage()));
        }
      }
    } on AuthException catch (e) {
      if (!mounted) return;
      final msg = e.message.toLowerCase();

      // If account already exists, silently sign them in instead
      if (msg.contains('already registered') ||
          msg.contains('already exists') ||
          msg.contains('user already registered')) {
        _handleExistingAccount(email, password);
      } else {
        _msg(_friendlyError(e.message), err: true);
      }
    } catch (e) {
      if (mounted) _msg('Sign up failed. Please try again.', err: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ─── Auto sign-in for existing accounts ──────────────────────────────────

  Future<void> _handleExistingAccount(String email, String password) async {
    setState(() {
      _signingInExisting = true;
      _isLoading = true;
    });

    // Show a friendly message first
    _msg('Account found — signing you in! 👋');

    try {
      final res = await _auth.signIn(email: email, password: password);
      if (!mounted) return;

      if (res.user != null) {
        // Already had an account — skip onboarding, go straight to app
        // AuthGate's StreamBuilder will handle this automatically
      }
    } on AuthException catch (e) {
      if (!mounted) return;
      final msg = e.message.toLowerCase();
      if (msg.contains('invalid') || msg.contains('credentials')) {
        // Wrong password for existing account
        _showWrongPasswordDialog(email);
      } else {
        _msg(_friendlyError(e.message), err: true);
      }
    } catch (e) {
      if (mounted) _msg('Sign in failed. Please try again.', err: true);
    } finally {
      if (mounted) setState(() {
        _isLoading = false;
        _signingInExisting = false;
      });
    }
  }

  void _showWrongPasswordDialog(String email) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Account Already Exists',
            style: TextStyle(fontWeight: FontWeight.w700)),
        content: Text(
          'An account for $email already exists but the password didn\'t match.\n\n'
              'Go back to the login page to sign in or reset your password.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Stay Here'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context); // back to login
            },
            child: const Text('Go to Login'),
          ),
        ],
      ),
    );
  }

  // ─── OAuth ────────────────────────────────────────────────────────────────

  Future<void> _googleSignUp() async {
    setState(() => _isGoogleLoading = true);
    try {
      await _auth.signInWithGoogle();
    } catch (e) {
      if (mounted) _msg('Google sign-up failed. Please try again.', err: true);
    } finally {
      if (mounted) setState(() => _isGoogleLoading = false);
    }
  }

  Future<void> _appleSignUp() async {
    setState(() => _isAppleLoading = true);
    try {
      await _auth.signInWithApple();
    } catch (e) {
      if (mounted) _msg('Apple sign-up failed. Please try again.', err: true);
    } finally {
      if (mounted) setState(() => _isAppleLoading = false);
    }
  }

  // ─── Verify dialog ────────────────────────────────────────────────────────

  void _showVerifyDialog(String email) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Check your inbox 📬',
            style: TextStyle(fontWeight: FontWeight.w700)),
        content: Text(
          'We sent a verification link to $email.\n\n'
              'Click the link to activate your account, then come back to sign in.',
        ),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await _auth.resendVerificationEmail(email);
              if (mounted) _msg('Verification email resent!');
            },
            child: const Text('Resend Email'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context); // back to login
            },
            child: const Text('Go to Login'),
          ),
        ],
      ),
    );
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────

  String _friendlyError(String message) {
    final m = message.toLowerCase();
    if (m.contains('invalid email')) return 'Please enter a valid email address';
    if (m.contains('weak password')) return 'Please choose a stronger password';
    if (m.contains('rate limit') || m.contains('too many')) {
      return 'Too many attempts. Please wait a moment';
    }
    return message;
  }

  void _msg(String m, {bool err = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(m),
      backgroundColor: err ? kSecondary : kTeal,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? kDarkBg : kSurface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_rounded,
              color: isDark ? Colors.white : kDarkBg, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [

                // Logo
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [kPrimary, Color(0xFF7B74FF)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: kPrimary.withValues(alpha: 0.3),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.school_rounded,
                      size: 64, color: Colors.white),
                ),

                const SizedBox(height: 32),

                // Header card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: isDark ? kDarkCard : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: isDark ? [] : [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 4))
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _signingInExisting
                            ? 'Welcome Back! 👋'
                            : 'Create Account 🚀',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : kDarkBg,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _signingInExisting
                            ? 'Signing you into your existing account'
                            : 'Join StudyDeck and start learning smarter',
                        style: TextStyle(
                            fontSize: 14, color: Colors.grey[500]),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Form card
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: isDark ? kDarkCard : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: isDark ? [] : [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 4))
                    ],
                  ),
                  child: Column(children: [

                    _field(_usernameCtrl, 'Username',
                        Icons.person_outline_rounded, isDark: isDark),
                    const SizedBox(height: 14),
                    _field(_emailCtrl, 'Email',
                        Icons.email_outlined, isDark: isDark,
                        keyboard: TextInputType.emailAddress),
                    const SizedBox(height: 14),
                    _field(_passwordCtrl, 'Password',
                        Icons.lock_outline_rounded, isDark: isDark,
                        obscure: _obscurePass,
                        toggle: () =>
                            setState(() => _obscurePass = !_obscurePass)),
                    const SizedBox(height: 14),
                    _field(_confirmCtrl, 'Confirm Password',
                        Icons.lock_outline_rounded, isDark: isDark,
                        obscure: _obscureConfirm,
                        toggle: () =>
                            setState(() => _obscureConfirm = !_obscureConfirm)),

                    const SizedBox(height: 8),

                    // Password hints
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _passwordHint('At least 8 characters',
                              _passwordCtrl.text.length >= 8),
                          _passwordHint('Contains a number',
                              _passwordCtrl.text.contains(RegExp(r'[0-9]'))),
                          _passwordHint('Passwords match',
                              _passwordCtrl.text.isNotEmpty &&
                                  _passwordCtrl.text == _confirmCtrl.text),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Submit button
                    SizedBox(
                      width: double.infinity, height: 56,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _signUp,
                        child: _isLoading
                            ? const SizedBox(
                            height: 20, width: 20,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2))
                            : Text(
                            _signingInExisting
                                ? 'Signing In...'
                                : 'Create Account',
                            style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700)),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Divider
                    Row(children: [
                      Expanded(
                          child: Divider(
                              color: Colors.grey[300], thickness: 1)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text('OR',
                            style: TextStyle(
                                color: Colors.grey[500],
                                fontSize: 12,
                                fontWeight: FontWeight.w600)),
                      ),
                      Expanded(
                          child: Divider(
                              color: Colors.grey[300], thickness: 1)),
                    ]),

                    const SizedBox(height: 24),

                    _socialBtn(
                      label: 'Continue with Google',
                      icon: Icons.g_mobiledata_rounded,
                      isLoading: _isGoogleLoading,
                      onTap: _googleSignUp,
                      isDark: isDark,
                    ),
                    const SizedBox(height: 12),

                    // Apple only on iOS
                    if (Theme.of(context).platform == TargetPlatform.iOS ||
                        Theme.of(context).platform == TargetPlatform.macOS) ...[
                      _socialBtn(
                        label: 'Continue with Apple',
                        icon: Icons.apple,
                        isLoading: _isAppleLoading,
                        onTap: _appleSignUp,
                        isDark: isDark,
                      ),
                      const SizedBox(height: 12),
                    ],

                    Text(
                      'By signing up you agree to our Terms & Privacy Policy',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 11, color: Colors.grey[400]),
                    ),
                  ]),
                ),

                const SizedBox(height: 24),

                // Sign in link
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('Already have an account?',
                      style: TextStyle(
                          color: Colors.grey[600], fontSize: 14)),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Sign In',
                        style: TextStyle(
                            color: kPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 14)),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── Widgets ──────────────────────────────────────────────────────────────

  Widget _passwordHint(String label, bool satisfied) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(children: [
        Icon(
          satisfied ? Icons.check_circle_rounded : Icons.circle_outlined,
          size: 13,
          color: satisfied ? kTeal : Colors.grey[400],
        ),
        const SizedBox(width: 6),
        Text(label,
            style: TextStyle(
                fontSize: 12,
                color: satisfied ? kTeal : Colors.grey[400])),
      ]),
    );
  }

  Widget _field(
      TextEditingController ctrl,
      String hint,
      IconData icon, {
        bool obscure = false,
        VoidCallback? toggle,
        TextInputType keyboard = TextInputType.text,
        required bool isDark,
      }) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2C2C2F) : const Color(0xFFF7F7FB),
        borderRadius: BorderRadius.circular(12),
      ),
      child: TextField(
        controller: ctrl,
        obscureText: obscure,
        keyboardType: keyboard,
        onChanged: (_) => setState(() {}), // refresh password hints
        style: TextStyle(
            color: isDark ? Colors.white : kDarkBg),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: Colors.grey[400]),
          prefixIcon: Padding(
            padding: const EdgeInsets.all(12),
            child: Icon(icon, color: kPrimary, size: 20),
          ),
          suffixIcon: toggle != null
              ? IconButton(
              icon: Icon(
                obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: Colors.grey[500],
                size: 20,
              ),
              onPressed: toggle)
              : null,
          border: InputBorder.none,
          contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
      ),
    );
  }

  Widget _socialBtn({
    required String label,
    required IconData icon,
    required bool isLoading,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton.icon(
        onPressed: isLoading ? null : onTap,
        icon: isLoading
            ? SizedBox(
            height: 18,
            width: 18,
            child: CircularProgressIndicator(
                strokeWidth: 2,
                color: isDark ? Colors.white : kDarkBg))
            : Icon(icon,
            color: isDark ? Colors.white : kDarkBg, size: 24),
        label: Text(label,
            style: TextStyle(
                color: isDark ? Colors.white : kDarkBg,
                fontWeight: FontWeight.w600,
                fontSize: 14)),
        style: OutlinedButton.styleFrom(
          side: BorderSide(
              color: isDark ? Colors.white12 : Colors.grey.shade300),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
          backgroundColor:
          isDark ? const Color(0xFF2C2C2F) : const Color(0xFFF7F7FB),
        ),
      ),
    );
  }
}