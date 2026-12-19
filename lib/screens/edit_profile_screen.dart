import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/app_user.dart';
import '../services/auth_service.dart';
import '../widgets/ui_bits.dart';

typedef SaveProfileCallback = Future<AppUser> Function({
  required AppUser currentUser,
  required String displayName,
  required String email,
  required String phone,
  String? photoBase64,
  String currentPassword,
  String newPassword,
});

/// Screen allowing any signed-in user to edit their profile picture and
/// account credentials (name, email, phone, and password).
class EditProfileScreen extends StatefulWidget {
  final AppUser user;
  final SaveProfileCallback? onSave;
  final Future<String?> Function()? onPickPhotoBase64;

  const EditProfileScreen({
    super.key,
    required this.user,
    this.onSave,
    this.onPickPhotoBase64,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _phoneCtrl;
  final _currentPasswordCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  String? _photoBase64;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.user.displayName ?? '');
    _emailCtrl = TextEditingController(text: widget.user.email);
    _phoneCtrl = TextEditingController(text: widget.user.phone ?? '');
    _photoBase64 = widget.user.photoBase64;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _currentPasswordCtrl.dispose();
    _newPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      String? encoded;
      if (widget.onPickPhotoBase64 != null) {
        encoded = await widget.onPickPhotoBase64!();
      } else {
        final source = await showModalBottomSheet<ImageSource>(
          context: context,
          builder: (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('Choose from gallery'),
                  onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: const Text('Take a photo'),
                  onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
                ),
              ],
            ),
          ),
        );
        if (source == null) return;
        final file = await ImagePicker().pickImage(
          source: source,
          maxWidth: 512,
          imageQuality: 70,
        );
        if (file == null) return;
        final bytes = await file.readAsBytes();
        encoded = base64Encode(bytes);
      }

      if (encoded != null && encoded.isNotEmpty) {
        setState(() => _photoBase64 = encoded);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not pick profile photo: $e')),
      );
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _saving) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final saver = widget.onSave ?? AuthService.updateUserCredentials;
      final updated = await saver(
        currentUser: widget.user,
        displayName: _nameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        photoBase64: _photoBase64,
        currentPassword: _currentPasswordCtrl.text,
        newPassword: _newPasswordCtrl.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile & credentials updated.')),
      );
      Navigator.of(context).pop(updated);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final emailChanged =
        _emailCtrl.text.trim().toLowerCase() !=
        widget.user.email.trim().toLowerCase();
    final passwordChanged = _newPasswordCtrl.text.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile & credentials')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: Column(
                children: [
                  GestureDetector(
                    key: const ValueKey('profile-photo-picker'),
                    onTap: _pickPhoto,
                    child: Stack(
                      children: [
                        _ProfileAvatar(
                          photoBase64: _photoBase64,
                          initials: widget.user.initials,
                          radius: 44,
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: CircleAvatar(
                            radius: 15,
                            backgroundColor: theme.colorScheme.primary,
                            child: Icon(
                              Icons.camera_alt_outlined,
                              size: 16,
                              color: theme.colorScheme.onPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _pickPhoto,
                    child: const Text('Change profile picture'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const SectionLabel('Account details'),
            TextFormField(
              key: const ValueKey('profile-name-field'),
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Full name',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Enter your full name';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('profile-email-field'),
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Email address',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                final text = v?.trim() ?? '';
                if (text.isEmpty || !text.contains('@')) {
                  return 'Enter a valid email address';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('profile-phone-field'),
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone number',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            const SectionLabel('Security & password'),
            TextFormField(
              key: const ValueKey('profile-current-password-field'),
              controller: _currentPasswordCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Current password (required for email/password change)',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                if ((emailChanged || passwordChanged) &&
                    (v == null || v.isEmpty)) {
                  return 'Enter your current password';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('profile-new-password-field'),
              controller: _newPasswordCtrl,
              obscureText: true,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'New password (leave blank to keep current)',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                if (v != null && v.isNotEmpty && v.length < 6) {
                  return 'Password must be at least 6 characters';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('profile-confirm-password-field'),
              controller: _confirmPasswordCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Confirm new password',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                if (_newPasswordCtrl.text.isNotEmpty &&
                    v != _newPasswordCtrl.text) {
                  return 'Passwords do not match';
                }
                return null;
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              key: const ValueKey('profile-save-button'),
              onPressed: _saving ? null : _submit,
              child: Text(_saving ? 'Saving...' : 'Save changes'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileAvatar extends StatelessWidget {
  final String? photoBase64;
  final String initials;
  final double radius;

  const _ProfileAvatar({
    required this.photoBase64,
    required this.initials,
    required this.radius,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (photoBase64 != null && photoBase64!.isNotEmpty) {
      try {
        final bytes = base64Decode(photoBase64!);
        return CircleAvatar(
          radius: radius,
          backgroundImage: MemoryImage(bytes),
        );
      } catch (_) {}
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: theme.colorScheme.primaryContainer,
      child: Text(
        initials,
        style: TextStyle(
          fontSize: radius * 0.6,
          fontWeight: FontWeight.w700,
          color: theme.colorScheme.onPrimaryContainer,
        ),
      ),
    );
  }
}
