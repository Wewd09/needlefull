import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:needlefull/models/customer_order.dart';
import 'package:needlefull/screens/customer_payments_tab.dart';
import 'package:needlefull/screens/employee_orders_tab.dart';
import 'package:needlefull/services/order_service.dart';

class FakeOrderBackend implements OrderBackend {
  final List<CustomerOrder> _orders = [];
  final _listCtrl = StreamController<List<CustomerOrder>>.broadcast();
  final Map<String, StreamController<CustomerOrder?>> _docCtrls = {};

  void seed(List<CustomerOrder> initial) {
    _orders
      ..clear()
      ..addAll(initial);
    _emit();
  }

  void _emit() {
    _listCtrl.add(List.unmodifiable(_orders));
    for (final entry in _docCtrls.entries) {
      final match = _orders.where((o) => o.id == entry.key).firstOrNull;
      entry.value.add(match);
    }
  }

  @override
  Stream<List<CustomerOrder>> watchCustomerOrders(String email) {
    return Stream<List<CustomerOrder>>.multi((controller) {
      List<CustomerOrder> filtered() =>
          _orders.where((o) => o.customerEmail == email).toList();
      controller.add(filtered());
      final sub = _listCtrl.stream.listen((_) => controller.add(filtered()));
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<CustomerOrder>> watchEmployeeOrders(String email) {
    final normalized = email.trim().toLowerCase();
    return Stream<List<CustomerOrder>>.multi((controller) {
      List<CustomerOrder> filtered() => normalized.isEmpty
          ? const []
          : _orders
              .where(
                (o) =>
                    o.assignedEmployeeEmail.trim().toLowerCase() == normalized,
              )
              .toList();
      controller.add(filtered());
      final sub = _listCtrl.stream.listen((_) => controller.add(filtered()));
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<CustomerOrder>> watchAllOrders() {
    return Stream<List<CustomerOrder>>.multi((controller) {
      controller.add(List.unmodifiable(_orders));
      final sub = _listCtrl.stream.listen(controller.add);
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Stream<CustomerOrder?> watchOrder(String orderId) {
    final ctrl = _docCtrls.putIfAbsent(
      orderId,
      () => StreamController<CustomerOrder?>.broadcast(),
    );
    return Stream<CustomerOrder?>.multi((controller) {
      controller.add(_orders.where((o) => o.id == orderId).firstOrNull);
      final sub = ctrl.stream.listen(controller.add);
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Future<void> setOnlinePaymentRequested(String orderId, bool requested) async {
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx < 0) return;
    _orders[idx] = _orders[idx].copyWith(onlinePaymentRequested: requested);
    _emit();
  }

  @override
  Future<void> updateStaffOnlinePayment(
    String orderId, {
    required bool enabled,
    required String gcashNumber,
  }) async {
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx < 0) return;
    _orders[idx] = _orders[idx].copyWith(
      onlinePaymentEnabled: enabled,
      gcashNumber: gcashNumber.trim(),
    );
    _emit();
  }

  @override
  Future<void> uploadGcashReceipt(
    String orderId, {
    required String receiptBase64,
    String referenceNumber = '',
  }) async {
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx < 0) return;
    _orders[idx] = _orders[idx].copyWith(
      gcashReceiptBase64: receiptBase64,
      gcashReferenceNumber: referenceNumber.trim(),
      gcashReceiptUploadedAt: DateTime.now(),
    );
    _emit();
  }

  @override
  Future<void> assignEmployee(
    String orderId, {
    required String employeeId,
    required String employeeName,
    required String employeeEmail,
  }) async {
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx < 0) return;
    _orders[idx] = _orders[idx].copyWith(
      assignedEmployeeId: employeeId,
      assignedEmployeeName: employeeName,
      assignedEmployeeEmail: employeeEmail,
    );
    _emit();
  }

  void dispose() {
    _listCtrl.close();
    for (final c in _docCtrls.values) {
      c.close();
    }
  }
}

void main() {
  testWidgets(
    'Customer requests online payment, staff enables with GCash number, customer uploads photo',
    (WidgetTester tester) async {
      final backend = FakeOrderBackend();
      addTearDown(backend.dispose);

      backend.seed([
        CustomerOrder(
          id: 'order-1',
          customerEmail: 'olivia@example.com',
          itemName: 'Linen two-piece suit',
          serviceType: 'custom tailoring',
          dueDate: DateTime(2026, 12, 20),
          priority: 'high',
          notes: 'Natural linen',
          assignedEmployeeId: 'emp-1',
          assignedEmployeeName: 'Amara Okafor',
          assignedEmployeeEmail: 'amara@needlefull.com',
        ),
      ]);

      // 1x1 transparent PNG in base64 for receipt upload verification.
      final dummyPngBase64 = base64Encode(const <int>[
        137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0,
        1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 10, 73, 68,
        65, 84, 120, 156, 99, 0, 1, 0, 0, 5, 0, 1, 13, 10, 45, 180, 0, 0, 0, 0,
        73, 69, 78, 68, 174, 66, 96, 130,
      ]);

      // 0. Before customer requests online payment, tailor's enable switch is hidden.
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Scaffold(
            body: EmployeeOrdersTab(
              orderBackend: backend,
              employeeEmail: 'amara@needlefull.com',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Linen two-piece suit'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('staff-enable-online-payment-switch')),
        findsNothing,
      );

      // 1. Customer opens Payments tab, sees their order, and requests online payment.
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Scaffold(
            body: CustomerPaymentsTab(
              customerEmail: 'olivia@example.com',
              orderBackend: backend,
              onPickReceiptBase64: () async => dummyPngBase64,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Linen two-piece suit'), findsOneWidget);
      await tester.tap(find.text('Linen two-piece suit'));
      await tester.pumpAndSettle();

      final requestSwitch = find.byKey(
        const ValueKey('customer-request-online-payment-switch'),
      );
      expect(requestSwitch, findsOneWidget);
      await tester.tap(requestSwitch);
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Waiting for staff to enable online payment and provide a GCash number.',
        ),
        findsOneWidget,
      );

      // 2. Assigned staff opens EmployeeOrdersTab, sees the request, enables online payment & sets GCash number.
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Scaffold(
            body: EmployeeOrdersTab(
              orderBackend: backend,
              employeeEmail: 'amara@needlefull.com',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Online requested'), findsOneWidget);
      await tester.tap(find.text('Linen two-piece suit'));
      await tester.pumpAndSettle();

      expect(
        find.text('Customer requested online payment for this order.'),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey('staff-enable-online-payment-switch')),
      );
      await tester.enterText(
        find.byKey(const ValueKey('staff-gcash-number-field')),
        '0917 123 4567',
      );
      final saveBtn = find.byKey(const ValueKey('staff-save-payment-button'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      // 3. Customer returns to Payments tab -> order detail -> sees GCash number & uploads receipt photo.
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Scaffold(
            body: CustomerPaymentsTab(
              customerEmail: 'olivia@example.com',
              orderBackend: backend,
              onPickReceiptBase64: () async => dummyPngBase64,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('GCash ready'), findsOneWidget);
      await tester.tap(find.text('Linen two-piece suit'));
      await tester.pumpAndSettle();

      expect(find.text('0917 123 4567'), findsOneWidget);
      // Once tailor enabled online payment, customer's request toggle vanishes.
      expect(
        find.byKey(const ValueKey('customer-request-online-payment-switch')),
        findsNothing,
      );
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      final uploadBtn = find.byKey(
        const ValueKey('upload-gcash-receipt-button'),
      );
      await tester.ensureVisible(uploadBtn);
      await tester.tap(uploadBtn);
      await tester.pumpAndSettle();

      expect(find.text('Reference photo uploaded'), findsOneWidget);
    },
  );
}
