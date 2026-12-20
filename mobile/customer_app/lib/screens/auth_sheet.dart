import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';

Future<bool> showAuthSheet(BuildContext context) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => const _AuthSheetBody(),
  );
  return result == true;
}

class _AuthSheetBody extends StatefulWidget {
  const _AuthSheetBody();

  @override
  State<_AuthSheetBody> createState() => _AuthSheetBodyState();
}

class _AuthSheetBodyState extends State<_AuthSheetBody> {
  int _mode = 0; // 0: Password login, 1: Email OTP, 2: Create Account
  bool _busy = false;
  bool _otpSent = false;
  String? _message;
  bool _isError = false;

  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _code = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final state = context.read<AppState>();
    setState(() {
      _busy = true;
      _message = null;
      _isError = false;
    });

    String? err;
    if (_mode == 0) {
      err = await state.loginWithPassword(_email.text, _password.text);
      if (err == null && mounted) {
        Navigator.pop(context, true);
        return;
      }
    } else if (_mode == 1) {
      if (!_otpSent) {
        err = await state.requestOtp(_email.text);
        if (err == null) {
          setState(() {
            _otpSent = true;
            _message = '6-digit code sent to ${_email.text.trim()}.';
            _busy = false;
          });
          return;
        }
      } else {
        err = await state.verifyOtp(_email.text, _code.text);
        if (err == null && mounted) {
          Navigator.pop(context, true);
          return;
        }
      }
    } else {
      err = await state.signUpWithPassword(
        email: _email.text,
        password: _password.text,
        name: _name.text,
        phone: _phone.text,
      );
      if (err == null) {
        setState(() {
          _mode = 0;
          _message = 'Account created. Please check your email to verify, then sign in.';
          _busy = false;
        });
        return;
      }
    }

    if (mounted) {
      setState(() {
        _busy = false;
        _isError = true;
        _message = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Sign in to WashNLaundry', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text('Browse freely as a guest, or sign in to book and track orders.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 16),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Password', style: TextStyle(fontSize: 12))),
                ButtonSegment(value: 1, label: Text('Email OTP', style: TextStyle(fontSize: 12))),
                ButtonSegment(value: 2, label: Text('Sign Up', style: TextStyle(fontSize: 12))),
              ],
              selected: {_mode},
              onSelectionChanged: (s) => setState(() {
                _mode = s.first;
                _otpSent = false;
                _message = null;
              }),
            ),
            const SizedBox(height: 16),
            if (_mode == 2) ...[
              TextField(controller: _name, decoration: const InputDecoration(labelText: 'Full name')),
              const SizedBox(height: 10),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: '10-digit mobile number'),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email address'),
            ),
            if (_mode == 0 || _mode == 2) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _password,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password'),
              ),
            ],
            if (_mode == 1 && _otpSent) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _code,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: '6-digit verification code'),
              ),
            ],
            if (_message != null) ...[
              const SizedBox(height: 12),
              Text(
                _message!,
                style: TextStyle(fontSize: 12, color: _isError ? AppColors.danger : AppColors.success),
              ),
            ],
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white),
                    )
                  : Text(
                      _mode == 0
                          ? 'Sign In'
                          : _mode == 1
                              ? (_otpSent ? 'Verify & Sign In' : 'Send Code')
                              : 'Create Account',
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
