import 'package:cloud_firestore/cloud_firestore.dart';

import 'app_user.dart';

/// Employee / team member record stored in Firestore `users/{id}`.
class TeamMember {
  final String id;
  final String? uid;
  final String email;
  final String displayName;
  final String role; // 'employee' | 'admin'
  final String jobTitle;
  final String phone;
  final bool onShift;
  final int activeOrders;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const TeamMember({
    required this.id,
    this.uid,
    required this.email,
    required this.displayName,
    this.role = 'employee',
    this.jobTitle = 'Tailor',
    this.phone = '',
    this.onShift = true,
    this.activeOrders = 0,
    this.createdAt,
    this.updatedAt,
  });

  String get effectiveName {
    final trimmed = displayName.trim();
    if (trimmed.isNotEmpty) return trimmed;
    final atIndex = email.indexOf('@');
    if (atIndex > 0) return email.substring(0, atIndex);
    return email.isNotEmpty ? email : 'Team Member';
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

  String get workloadLabel {
    if (activeOrders <= 0) return 'No active orders';
    if (activeOrders == 1) return '1 active order';
    return '$activeOrders active orders';
  }

  factory TeamMember.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return TeamMember.fromMap(doc.id, doc.data() ?? const <String, dynamic>{});
  }

  factory TeamMember.fromMap(String id, Map<String, dynamic> data) {
    final rawEmail = (data['email'] as String?)?.trim() ?? '';
    final email = rawEmail.isNotEmpty
        ? rawEmail
        : (id.contains('@') ? id : '');
    final rawOrders = data['activeOrders'];

    return TeamMember(
      id: id,
      uid: (data['uid'] as String?)?.trim(),
      email: email,
      displayName: (data['displayName'] as String?)?.trim() ?? '',
      role: AppUser.normalizeRole(data['role']).isEmpty
          ? 'employee'
          : AppUser.normalizeRole(data['role']),
      jobTitle: ((data['jobTitle'] as String?)?.trim().isNotEmpty == true)
          ? (data['jobTitle'] as String).trim()
          : 'Tailor',
      phone: (data['phone'] as String?)?.trim() ?? '',
      onShift: data['onShift'] is bool ? data['onShift'] as bool : true,
      activeOrders: rawOrders is num ? rawOrders.toInt() : 0,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }
}
