import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../services/auth_service.dart';

class MfaSetupScreen extends StatefulWidget {
  const MfaSetupScreen({super.key});

  @override
  State<MfaSetupScreen> createState() => _MfaSetupScreenState();
}

class _MfaSetupScreenState extends State<MfaSetupScreen> {
  final _authService = AuthService();
  final _codeController = TextEditingController();
  String? _qrUri;
  String? _factorId;

  @override
  void initState() {
    super.initState();
    _startEnrollment();
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _startEnrollment() async {
    final result = await _authService.enrollMfa();
    setState(() {
      _qrUri = result.qrUri;
      _factorId = result.factorId;
    });
  }

  Future<void> _confirmSetup() async {
    try {
      await _authService.verifyMfaEnrollment(
        factorId: _factorId!,
        code: _codeController.text.trim(),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid code, try again')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Set Up 2FA')),
      body: _qrUri == null
          ? const Center(child: CircularProgressIndicator())
          : Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Text('Scan this with Google Authenticator or Authy'),
            const SizedBox(height: 16),
            QrImageView(data: _qrUri!, size: 200),
            const SizedBox(height: 24),
            TextField(
              controller: _codeController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                labelText: 'Enter 6-digit code',
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _confirmSetup,
              child: const Text('Confirm'),
            ),
          ],
        ),
      ),
    );
  }
}