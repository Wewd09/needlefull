import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/team_member.dart';

/// Abstraction over employee CRUD so [AdminTeamTab] works against Firestore
/// in production and an in-memory fake in widget tests.
abstract class TeamBackend {
  Stream<List<TeamMember>> watchEmployees();

  Future<void> createEmployee({
    required String displayName,
    required String email,
    required String jobTitle,
    String phone = '',
    bool onShift = true,
  });

  Future<void> updateEmployee(
    TeamMember member, {
    required String displayName,
    required String email,
    required String jobTitle,
    required String phone,
    required bool onShift,
    required String role,
  });

  Future<void> toggleOnShift(TeamMember member, bool onShift);

  Future<void> deleteEmployee(TeamMember member);
}

class TeamException implements Exception {
  final String message;
  const TeamException(this.message);

  @override
  String toString() => message;
}

/// Production Firestore implementation storing employees in `users/{id}`.
class FirebaseTeamBackend implements TeamBackend {
  FirebaseTeamBackend._();

  static final FirebaseTeamBackend instance = FirebaseTeamBackend._();

  static CollectionReference<Map<String, dynamic>> get _users =>
      FirebaseFirestore.instance.collection('users');

  @override
  Stream<List<TeamMember>> watchEmployees() {
    if (Firebase.apps.isEmpty) return Stream.value(const []);
    return _users.where('role', isEqualTo: 'employee').snapshots().map((snap) {
      final members = snap.docs.map(TeamMember.fromFirestore).toList();
      members.sort((a, b) {
        if (a.onShift != b.onShift) return a.onShift ? -1 : 1;
        return a.effectiveName.toLowerCase().compareTo(
              b.effectiveName.toLowerCase(),
            );
      });
      return members;
    });
  }

  @override
  Future<void> createEmployee({
    required String displayName,
    required String email,
    required String jobTitle,
    String phone = '',
    bool onShift = true,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty || !normalizedEmail.contains('@')) {
      throw const TeamException('Enter a valid employee email address.');
    }

    final existingByDoc = await _users.doc(normalizedEmail).get();
    final existingByQuery = await _users
        .where('email', isEqualTo: normalizedEmail)
        .limit(1)
        .get();
    if (existingByDoc.exists || existingByQuery.docs.isNotEmpty) {
      throw const TeamException(
        'A user with this email already exists in Needlefull.',
      );
    }

    await _users.doc(normalizedEmail).set({
      'email': normalizedEmail,
      'displayName': displayName.trim(),
      'role': 'employee',
      'jobTitle': jobTitle.trim().isEmpty ? 'Tailor' : jobTitle.trim(),
      'phone': phone.trim(),
      'onShift': onShift,
      'activeOrders': 0,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> updateEmployee(
    TeamMember member, {
    required String displayName,
    required String email,
    required String jobTitle,
    required String phone,
    required bool onShift,
    required String role,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty || !normalizedEmail.contains('@')) {
      throw const TeamException('Enter a valid employee email address.');
    }

    await _users.doc(member.id).update({
      'email': normalizedEmail,
      'displayName': displayName.trim(),
      'role': role,
      'jobTitle': jobTitle.trim().isEmpty ? 'Tailor' : jobTitle.trim(),
      'phone': phone.trim(),
      'onShift': onShift,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> toggleOnShift(TeamMember member, bool onShift) async {
    await _users.doc(member.id).update({
      'email': member.email,
      'role': member.role,
      'onShift': onShift,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> deleteEmployee(TeamMember member) async {
    await _users.doc(member.id).delete();
  }
}
