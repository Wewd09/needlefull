import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/app_user.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../services/order_service.dart';
import '../services/product_service.dart';
import '../services/team_service.dart';
import 'admindashboard.dart';
import 'customerdashboard.dart';
import 'email_verification_screen.dart';
import 'employeedashboard.dart';
import 'registration_screen.dart';
import 'set_password_screen.dart';

/// Single sign-in screen for all roles. After Firebase Auth succeeds, the
/// user's role is read from their `users/{uid}` Firestore document and the
/// matching dashboard is shown.
class LoginScreen extends StatefulWidget {
  final String? notice;

  const LoginScreen({super.key, this.notice});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscure = true;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.notice != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(widget.notice!)));
        }
      });
    }
    if (Firebase.apps.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _resumePendingRegistration();
      });
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _resumePendingRegistration() async {
    try {
      if (!await AuthService.hasPendingPasswordSetup()) return;
      final email = AuthService.currentEmail;
      if (email == null) return;
      final emailVerified = await AuthService.refreshCurrentEmailVerified();
      if (!mounted) return;

      final screen = emailVerified
          ? SetPasswordScreen(email: email)
          : const EmailVerificationScreen(setPasswordAfterVerification: true);
      Navigator.of(context)
          .pushReplacement(MaterialPageRoute(builder: (_) => screen));
    } on AuthException catch (e) {
      if (mounted) _showError(e.message);
    }
  }

  Future<void> _login() async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;

    if (email.isEmpty || password.isEmpty) {
      _showError('Please enter your email and password');
      return;
    }

    setState(() => _loading = true);
    try {
      final user = await AuthService.signIn(email, password);
      if (!mounted) return;
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => dashboardForRole(user)));
    } on UnverifiedEmailException {
      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const EmailVerificationScreen()),
        );
      }
    } on AuthException catch (e) {
      _showError(e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _register() async {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const RegistrationScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.content_cut,
                    size: 64,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Needlefull',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Sign in to your account',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.mail_outline),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _passwordCtrl,
                    obscureText: _obscure,
                    onSubmitted: (_) => _login(),
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscure ? Icons.visibility_off : Icons.visibility,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _loading ? null : _login,
                    child: _loading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Login'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _loading ? null : _register,
                    child: const Text('Register'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget dashboardForRole(
  AppUser? user, {
  CustomerOrderStreamFactory? orderStreamFactory,
  OrderBackend? orderBackend,
  ChatBackend? chatBackend,
  TeamBackend? teamBackend,
  ProductBackend? productBackend,
}) {
  switch (user?.role) {
    case 'admin':
      return AdminDashboard(
        user: user!,
        chatBackend: chatBackend,
        teamBackend: teamBackend,
        orderBackend: orderBackend,
        productBackend: productBackend,
      );
    case 'employee':
      return EmployeeDashboard(
        user: user!,
        chatBackend: chatBackend,
        orderBackend: orderBackend,
      );
    case 'customer':
      return CustomerDashboard(
        user: user!,
        orderStreamFactory: orderStreamFactory,
        orderBackend: orderBackend,
        chatBackend: chatBackend,
        productBackend: productBackend,
      );
    default:
      return const _NoRoleScreen();
  }
}

class _NoRoleScreen extends StatelessWidget {
  const _NoRoleScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('No Access')),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'This account is not registered in Needlefull yet. '
            'Please contact your administrator.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
