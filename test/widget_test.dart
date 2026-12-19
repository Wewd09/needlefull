import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:needlefull/main.dart';
import 'package:needlefull/models/app_user.dart';
import 'package:needlefull/models/customer_order.dart';
import 'package:needlefull/screens/login_screen.dart';
import 'package:needlefull/screens/create_order_screen.dart';
import 'package:needlefull/screens/set_password_screen.dart';
import 'package:needlefull/widgets/customer_orders_panel.dart';

void main() {
  testWidgets('Login screen smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const NeedlefullApp());

    expect(find.text('Needlefull'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Register'), findsOneWidget);
  });

  testWidgets('LoginScreen renders standalone', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    expect(find.text('Needlefull'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
  });

  testWidgets('Register opens the email-only registration page', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();

    expect(find.text('Register with your email'), findsOneWidget);
    expect(find.text('Send verification email'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('Password setup rejects a mismatched confirmation', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: SetPasswordScreen(email: 'person@example.com')),
    );

    await tester.enterText(find.byType(TextField).at(0), 'Secret123');
    await tester.enterText(find.byType(TextField).at(1), 'Different123');
    await tester.tap(find.text('Create account'));
    await tester.pump();

    expect(find.text('Passwords do not match'), findsOneWidget);
  });

  testWidgets('Customer role opens the customer interface', (
    WidgetTester tester,
  ) async {
    const user = AppUser(
      uid: 'customer-id',
      email: 'customer@example.com',
      role: 'customer',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: dashboardForRole(
          user,
          orderStreamFactory: (_) =>
              Stream<List<CustomerOrder>>.value(const []),
        ),
      ),
    );

    expect(find.text('Needlefull / Shop Customer'), findsOneWidget);
    expect(find.text('My orders'), findsOneWidget);
  });

  testWidgets('Admin role opens the admin interface', (
    WidgetTester tester,
  ) async {
    const user = AppUser(
      uid: 'admin-id',
      email: 'admin@example.com',
      role: 'admin',
    );
    await tester.pumpWidget(MaterialApp(home: dashboardForRole(user)));

    expect(find.text('Needlefull / Shop Manager'), findsOneWidget);
    expect(find.text('Team'), findsOneWidget);
  });

  test('Firestore role values are normalized', () {
    expect(AppUser.normalizeRole(' Admin '), 'admin');
    expect(AppUser.normalizeRole('CUSTOMER'), 'customer');
    expect(AppUser.normalizeRole(null), isEmpty);
  });

  testWidgets('Create order form requires item, service, and needed-by date', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: CreateOrderScreen()));

    final createOrderButton = find.byKey(const ValueKey('create-order-submit'));
    await tester.ensureVisible(createOrderButton);
    await tester.tap(createOrderButton);
    await tester.pumpAndSettle();

    expect(find.text('Enter an item name'), findsOneWidget);
    expect(find.text('Choose a service type'), findsOneWidget);
    expect(find.text('Choose when the order is needed'), findsOneWidget);
  });

  testWidgets('Customer order panel shows empty state and opens order form', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomerOrdersPanel(
            customerEmail: 'customer@example.com',
            streamFactory: (_) => Stream.value(const []),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('No orders assigned to customer@example.com yet.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Create an order'));
    await tester.pumpAndSettle();
    expect(find.text('Tell us what you need'), findsOneWidget);
  });

  testWidgets('Customer order panel shows orders for the signed-in email', (
    WidgetTester tester,
  ) async {
    final order = CustomerOrder(
      id: 'order-1',
      customerEmail: 'customer@example.com',
      itemName: 'Linen jacket',
      serviceType: 'alteration',
      dueDate: DateTime(2027, 5, 10),
      priority: 'high',
      notes: 'Shorten the sleeves',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomerOrdersPanel(
            customerEmail: 'customer@example.com',
            streamFactory: (_) => Stream.value([order]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Linen jacket'), findsOneWidget);
    expect(find.text('Alteration'), findsOneWidget);
    expect(find.text('High'), findsOneWidget);
    expect(find.text('Notes: Shorten the sleeves'), findsOneWidget);
    expect(find.text('Create an order'), findsOneWidget);
  });
}
