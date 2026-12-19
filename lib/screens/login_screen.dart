import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/app_user.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../services/order_service.dart';
import '../services/product_service.dart';
import '../services/team_service.dart';
import '../widgets/extravagant_background.dart';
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
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: ExtravagantBackground(
        subtle: false,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              theme.colorScheme.secondary,
                              theme.colorScheme.tertiary,
                              theme.colorScheme.primary,
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.2),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.content_cut,
                          size: 40,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Needlefull',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: isDark
                            ? Colors.white
                            : const Color(0xFF1F2421),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Bespoke Tailoring & Studio',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? Colors.white70
                            : const Color(0xFF3E352F),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: (isDark
                                ? const Color(0xFF102224)
                                : Colors.white)
                            .withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.55),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.14),
                            blurRadius: 24,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Welcome back',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Sign in to your account',
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 20),
                          TextField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              prefixIcon: Icon(Icons.mail_outline),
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
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility_off
                                      : Icons.visibility,
                                ),
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                              ),
                            ),
                          ),
                          const SizedBox(height: 22),
                          FilledButton(
                            onPressed: _loading ? null : _login,
                            child: _loading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Login'),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            onPressed: _loading ? null : _register,
                            child: const Text('Register'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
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
