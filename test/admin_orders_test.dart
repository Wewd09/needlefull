import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:needlefull/models/customer_order.dart';
import 'package:needlefull/models/team_member.dart';
import 'package:needlefull/screens/admin_orders_tab.dart';
import 'package:needlefull/screens/employee_orders_tab.dart';

import 'payment_flow_test.dart';
import 'team_test.dart';

void main() {
  testWidgets(
    'Manager can view unassigned orders, assign a tailor, and unassign',
    (WidgetTester tester) async {
      final orderBackend = FakeOrderBackend();
      final teamBackend = FakeTeamBackend();
      addTearDown(() {
        orderBackend.dispose();
        teamBackend.dispose();
      });

      orderBackend.seed([
        CustomerOrder(
          id: 'order-1',
          customerEmail: 'olivia@example.com',
          itemName: 'Linen two-piece suit',
          serviceType: 'custom tailoring',
          dueDate: DateTime(2026, 12, 20),
          priority: 'high',
          notes: 'Natural linen',
        ),
      ]);

      teamBackend.seed([
        const TeamMember(
          id: 'amara@needlefull.com',
          email: 'amara@needlefull.com',
          displayName: 'Amara Okafor',
          jobTitle: 'Senior tailor',
          onShift: true,
        ),
      ]);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AdminOrdersTab(
              orderBackend: orderBackend,
              teamBackend: teamBackend,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Unassigned (1)'), findsOneWidget);
      expect(find.text('Linen two-piece suit'), findsOneWidget);

      // Tap the order to open the Assign Tailor sheet.
      await tester.tap(find.text('Linen two-piece suit'));
      await tester.pumpAndSettle();

      expect(find.text('Assign tailor'), findsOneWidget);
      expect(find.text('Amara Okafor'), findsOneWidget);

      // Assign Amara Okafor.
      await tester.tap(find.text('Amara Okafor'));
      await tester.pumpAndSettle();

      expect(find.text('Assigned (1)'), findsOneWidget);
      expect(find.text('Tailor: Amara Okafor'), findsOneWidget);

      // Tap again and unassign.
      await tester.tap(find.text('Linen two-piece suit'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Unassign current tailor'));
      await tester.pumpAndSettle();

      expect(find.text('Unassigned (1)'), findsOneWidget);
    },
  );

  testWidgets(
    'Orders assigned to one tailor are hidden from other tailors',
    (WidgetTester tester) async {
      final orderBackend = FakeOrderBackend();
      addTearDown(orderBackend.dispose);

      orderBackend.seed([
        CustomerOrder(
          id: 'order-a',
          customerEmail: 'olivia@example.com',
          itemName: 'Amara Suit Order',
          serviceType: 'custom tailoring',
          dueDate: DateTime(2026, 12, 20),
          priority: 'high',
          notes: '',
          assignedEmployeeId: 'amara@needlefull.com',
          assignedEmployeeName: 'Amara Okafor',
          assignedEmployeeEmail: 'amara@needlefull.com',
        ),
        CustomerOrder(
          id: 'order-b',
          customerEmail: 'daniel@example.com',
          itemName: 'Leo Shirt Order',
          serviceType: 'alteration',
          dueDate: DateTime(2026, 12, 21),
          priority: 'normal',
          notes: '',
          assignedEmployeeId: 'leo@needlefull.com',
          assignedEmployeeName: 'Leo Martins',
          assignedEmployeeEmail: 'leo@needlefull.com',
        ),
      ]);

      // Amara only sees Amara Suit Order, never Leo Shirt Order.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EmployeeOrdersTab(
              orderBackend: orderBackend,
              employeeEmail: 'amara@needlefull.com',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Amara Suit Order'), findsOneWidget);
      expect(find.text('Leo Shirt Order'), findsNothing);

      // Leo only sees Leo Shirt Order, never Amara Suit Order.
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Scaffold(
            body: EmployeeOrdersTab(
              orderBackend: orderBackend,
              employeeEmail: 'leo@needlefull.com',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Leo Shirt Order'), findsOneWidget);
      expect(find.text('Amara Suit Order'), findsNothing);
    },
  );
}
