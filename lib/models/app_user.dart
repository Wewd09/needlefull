import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// A signed-in user's profile, combining Firebase Auth with their
/// `users/{uid}` Firestore document.
class AppUser {
  final String uid;
  final String email;
  final String role; // 'admin' | 'employee' | 'customer'
  final String? displayName;
  final String? phone;
  final String? photoBase64;
  final DateTime? createdAt;

  const AppUser({
    required this.uid,
    required this.email,
    required this.role,
    this.displayName,
    this.phone,
    this.photoBase64,
    this.createdAt,
  });

  String get effectiveName {
    final trimmed = (displayName ?? '').trim();
    if (trimmed.isNotEmpty) return trimmed;
    final atIndex = email.indexOf('@');
    if (atIndex > 0) return email.substring(0, atIndex);
    return email.isNotEmpty ? email : 'User';
  }

  String get initials {
    final parts = effectiveName
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  AppUser copyWith({
    String? email,
    String? role,
    String? displayName,
    String? phone,
    String? photoBase64,
  }) {
    return AppUser(
      uid: uid,
      email: email ?? this.email,
      role: role ?? this.role,
      displayName: displayName ?? this.displayName,
      phone: phone ?? this.phone,
      photoBase64: photoBase64 ?? this.photoBase64,
      createdAt: createdAt,
    );
  }

  static String normalizeRole(Object? value) =>
      value is String ? value.trim().toLowerCase() : '';

  factory AppUser.fromFirestore(User authUser, Map<String, dynamic> data) {
    return AppUser(
      uid: authUser.uid,
      email: authUser.email ?? data['email'] ?? '',
      role: normalizeRole(data['role']),
      displayName: data['displayName'] ?? authUser.displayName,
      phone: data['phone'] as String?,
      photoBase64: data['photoBase64'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
