import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/gradient_button.dart';
import '../widgets/m2_logo.dart';
import 'login_screen.dart';
import 'main_screen.dart';

/// Two-step password reset:
/// 1. Request a reset code for your email (the server emails it when SMTP
///    is configured; in local development the code is shown on screen).
/// 2. Enter the code + a new password.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  bool _obscure = true;
  String? _info;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _requestCode() async {
    final email = _emailController.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      setState(() => _error = 'Please enter a valid email address.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    final auth = context.read<AuthProvider>();
    final response = await auth.forgotPassword(email);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _codeSent = true;
      _error = auth.errorMessage;
      final devToken = response['devResetToken']?.toString();
      if (devToken != null) {
        _codeController.text = devToken;
        _info =
            'Development mode: no email server is configured, so your reset code is shown here. In production it is emailed to you.';
      } else {
        _info =
            'If an account exists for that email, a reset code is on its way. It expires in 30 minutes.';
      }
    });
  }

  Future<void> _reset() async {
    final code = _codeController.text.trim();
    final password = _passwordController.text;
    if (code.isEmpty) {
      setState(() => _error = 'Enter the reset code from your email.');
      return;
    }
    if (password.length < 8) {
      setState(() => _error = 'Password must be at least 8 characters.');
      return;
    }
    if (password != _confirmController.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = context.read<AuthProvider>();
    final ok = await auth.resetPassword(code, password, _confirmController.text);
    if (!mounted) return;
    if (ok) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const MainScreen()),
        (route) => false,
      );
    } else {
      setState(() {
        _busy = false;
        _error = auth.errorMessage ?? 'Password reset failed.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PurpleGlowBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  width: 84,
                  height: 84,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: AppColors.gradientPrimary,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Icon(Icons.lock_rounded, color: Colors.white, size: 40),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Forgot Password?',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  _codeSent
                      ? 'Enter the reset code and choose a new password.'
                      : 'Enter your email address and we will send you a reset code.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textSecondary, height: 1.45),
                ),
                const SizedBox(height: 26),
                const _Label('Email address'),
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  enabled: !_codeSent,
                  decoration: const InputDecoration(
                    hintText: 'Enter your email address',
                    prefixIcon: Icon(Icons.mail_outline_rounded),
                  ),
                ),
                if (!_codeSent) ...[
                  const SizedBox(height: 18),
                  GradientButton(
                    label: 'Send reset code',
                    icon: Icons.send_rounded,
                    loading: _busy,
                    onPressed: _busy ? null : _requestCode,
                  ),
                ],
                if (_info != null) ...[
                  const SizedBox(height: 16),
                  _banner(_info!, AppColors.success),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  _banner(_error!, AppColors.danger),
                ],
                if (_codeSent) ...[
                  const SizedBox(height: 20),
                  const _Label('Reset code'),
                  TextField(
                    controller: _codeController,
                    decoration: const InputDecoration(
                      hintText: 'Paste the code from your email',
                      prefixIcon: Icon(Icons.key_rounded),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const _Label('New password'),
                  TextField(
                    controller: _passwordController,
                    obscureText: _obscure,
                    decoration: InputDecoration(
                      hintText: 'At least 8 characters',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        icon: Icon(_obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const _Label('Confirm new password'),
                  TextField(
                    controller: _confirmController,
                    obscureText: _obscure,
                    decoration: const InputDecoration(
                      hintText: 'Re-enter your new password',
                      prefixIcon: Icon(Icons.lock_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 20),
                  GradientButton(
                    label: 'Reset password',
                    icon: Icons.check_rounded,
                    loading: _busy,
                    onPressed: _busy ? null : _reset,
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text("Remembered it? ",
                        style: TextStyle(color: AppColors.textSecondary)),
                    TextButton(
                      onPressed: () => Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.primaryLight,
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text('Back to login',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _banner(String message, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(color == AppColors.danger ? Icons.error_outline_rounded : Icons.info_outline_rounded,
              color: color, size: 19),
          const SizedBox(width: 9),
          Expanded(
            child: Text(message,
                style: TextStyle(color: color, fontSize: 13.5, height: 1.4)),
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
    );
  }
}
