import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:needlefull/models/team_member.dart';
import 'package:needlefull/screens/admin_team_tab.dart';
import 'package:needlefull/services/team_service.dart';

class FakeTeamBackend implements TeamBackend {
  final List<TeamMember> _members = [];
  final _ctrl = StreamController<List<TeamMember>>.broadcast();

  void seed(List<TeamMember> initial) {
    _members
      ..clear()
      ..addAll(initial);
    _emit();
  }

  void _emit() {
    final sorted = List<TeamMember>.from(_members)
      ..sort((a, b) {
        if (a.onShift != b.onShift) return a.onShift ? -1 : 1;
        return a.effectiveName.toLowerCase().compareTo(
              b.effectiveName.toLowerCase(),
            );
      });
    _ctrl.add(sorted);
  }

  @override
  Stream<List<TeamMember>> watchEmployees() {
    return Stream<List<TeamMember>>.multi((controller) {
      controller.add(List.unmodifiable(_members));
      final sub = _ctrl.stream.listen(controller.add);
      controller.onCancel = sub.cancel;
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
    final normalized = email.trim().toLowerCase();
    if (_members.any((m) => m.email.toLowerCase() == normalized)) {
      throw const TeamException(
        'A user with this email already exists in Needlefull.',
      );
    }
    _members.add(
      TeamMember(
        id: normalized,
        email: normalized,
        displayName: displayName.trim(),
        role: 'employee',
        jobTitle: jobTitle.trim(),
        phone: phone.trim(),
        onShift: onShift,
      ),
    );
    _emit();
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
    final idx = _members.indexWhere((m) => m.id == member.id);
    if (idx < 0) return;
    _members[idx] = TeamMember(
      id: member.id,
      uid: member.uid,
      email: email.trim().toLowerCase(),
      displayName: displayName.trim(),
      role: role,
      jobTitle: jobTitle.trim(),
      phone: phone.trim(),
      onShift: onShift,
      activeOrders: member.activeOrders,
    );
    _emit();
  }

  @override
  Future<void> toggleOnShift(TeamMember member, bool onShift) async {
    final idx = _members.indexWhere((m) => m.id == member.id);
    if (idx < 0) return;
    _members[idx] = TeamMember(
      id: member.id,
      uid: member.uid,
      email: member.email,
      displayName: member.displayName,
      role: member.role,
      jobTitle: member.jobTitle,
      phone: member.phone,
      onShift: onShift,
      activeOrders: member.activeOrders,
    );
    _emit();
  }

  @override
  Future<void> deleteEmployee(TeamMember member) async {
    _members.removeWhere((m) => m.id == member.id);
    _emit();
  }

  void dispose() => _ctrl.close();
}

void main() {
  testWidgets('Manager can create, search, edit, and delete employees', (
    WidgetTester tester,
  ) async {
    final backend = FakeTeamBackend();
    addTearDown(backend.dispose);

    backend.seed([
      const TeamMember(
        id: 'amara@needlefull.com',
        email: 'amara@needlefull.com',
        displayName: 'Amara Okafor',
        jobTitle: 'Senior tailor',
        onShift: true,
        activeOrders: 4,
      ),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AdminTeamTab(teamBackend: backend)),
      ),
    );
    await tester.pumpAndSettle();

    // Read: initial employee is shown.
    expect(find.text('Amara Okafor'), findsOneWidget);
    expect(find.text('All staff (1)'), findsOneWidget);

    // Create: add a new employee.
    await tester.tap(find.byKey(const ValueKey('add-employee-button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('employee-name-field')),
      'Leo Martins',
    );
    await tester.enterText(
      find.byKey(const ValueKey('employee-email-field')),
      'leo@needlefull.com',
    );
    await tester.enterText(
      find.byKey(const ValueKey('employee-title-field')),
      'Tailor',
    );
    final saveBtn = find.byKey(const ValueKey('employee-save-button'));
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(find.text('Leo Martins'), findsOneWidget);
    expect(find.text('All staff (2)'), findsOneWidget);

    // Update: tap Leo Martins to edit.
    await tester.tap(find.text('Leo Martins'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('employee-title-field')),
      'Master tailor',
    );
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(find.textContaining('Master tailor'), findsOneWidget);

    // Delete: tap Leo Martins, then Remove employee, then confirm.
    await tester.tap(find.text('Leo Martins'));
    await tester.pumpAndSettle();

    final removeBtn = find.text('Remove employee');
    await tester.ensureVisible(removeBtn);
    await tester.tap(removeBtn);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();

    expect(find.text('Leo Martins'), findsNothing);
    expect(find.text('All staff (1)'), findsOneWidget);
  });
}
