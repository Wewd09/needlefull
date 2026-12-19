import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/customer_order.dart';
import 'auth_service.dart';

typedef CustomerOrderStreamFactory = Stream<List<CustomerOrder>> Function(
  String email,
);

/// Abstraction over order & payment operations so screens work against Firestore
/// in production and an in-memory fake in widget tests.
abstract class OrderBackend {
  Stream<List<CustomerOrder>> watchCustomerOrders(String email);

  Stream<List<CustomerOrder>> watchEmployeeOrders(String email);

  Stream<List<CustomerOrder>> watchAllOrders();

  Stream<CustomerOrder?> watchOrder(String orderId);

  Future<void> setOnlinePaymentRequested(String orderId, bool requested);

  Future<void> updateStaffOnlinePayment(
    String orderId, {
    required bool enabled,
    required String gcashNumber,
  });

  Future<void> uploadGcashReceipt(
    String orderId, {
    required String receiptBase64,
    String referenceNumber = '',
  });

  Future<void> assignEmployee(
    String orderId, {
    required String employeeId,
    required String employeeName,
    required String employeeEmail,
  });
}

class OrderService {
  OrderService._();

  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static Stream<List<CustomerOrder>> watchCustomerOrders(String email) {
    if (Firebase.apps.isEmpty) return Stream.value(const []);
    final customerEmail = email.trim();
    return _db
        .collection('orders')
        .where('customerEmail', isEqualTo: customerEmail)
        .snapshots()
        .map((snapshot) {
          final orders = snapshot.docs
              .map(CustomerOrder.fromFirestore)
              .toList();
          orders.sort((a, b) {
            final aCreated =
                a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            final bCreated =
                b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            return bCreated.compareTo(aCreated);
          });
          return orders;
        });
  }

  static Future<void> createCustomerOrder({
    required String itemName,
    required String serviceType,
    required DateTime dueDate,
    required String priority,
    required String notes,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    final customerEmail = user?.email?.trim();
    if (user == null || customerEmail == null || customerEmail.isEmpty) {
      throw const AuthException('Sign in before creating an order.');
    }

    final dateOnly = DateTime(dueDate.year, dueDate.month, dueDate.day);
    await _db.collection('orders').add({
      'customerEmail': customerEmail,
      'itemName': itemName.trim(),
      'serviceType': serviceType,
      'dueDate': Timestamp.fromDate(dateOnly),
      'priority': priority,
      'notes': notes.trim(),
      'status': 'Received',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}

class FirebaseOrderBackend implements OrderBackend {
  FirebaseOrderBackend._();

  static final FirebaseOrderBackend instance = FirebaseOrderBackend._();

  static CollectionReference<Map<String, dynamic>> get _orders =>
      FirebaseFirestore.instance.collection('orders');

  @override
  Stream<List<CustomerOrder>> watchCustomerOrders(String email) =>
      OrderService.watchCustomerOrders(email);

  @override
  Stream<List<CustomerOrder>> watchEmployeeOrders(String email) {
    if (Firebase.apps.isEmpty) return Stream.value(const []);
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty) return Stream.value(const []);
    return _orders
        .where('assignedEmployeeEmail', isEqualTo: normalizedEmail)
        .snapshots()
        .map((snapshot) {
          final orders = snapshot.docs
              .map(CustomerOrder.fromFirestore)
              .toList();
          orders.sort((a, b) {
            final aCreated =
                a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            final bCreated =
                b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            return bCreated.compareTo(aCreated);
          });
          return orders;
        });
  }

  @override
  Stream<List<CustomerOrder>> watchAllOrders() {
    if (Firebase.apps.isEmpty) return Stream.value(const []);
    return _orders.snapshots().map((snapshot) {
      final orders = snapshot.docs.map(CustomerOrder.fromFirestore).toList();
      orders.sort((a, b) {
        final aCreated =
            a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bCreated =
            b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bCreated.compareTo(aCreated);
      });
      return orders;
    });
  }

  @override
  Stream<CustomerOrder?> watchOrder(String orderId) {
    if (Firebase.apps.isEmpty) return Stream.value(null);
    return _orders.doc(orderId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return CustomerOrder.fromFirestore(doc);
    });
  }

  @override
  Future<void> setOnlinePaymentRequested(String orderId, bool requested) async {
    await _orders.doc(orderId).update({
      'onlinePaymentRequested': requested,
    });
  }

  @override
  Future<void> updateStaffOnlinePayment(
    String orderId, {
    required bool enabled,
    required String gcashNumber,
  }) async {
    await _orders.doc(orderId).update({
      'onlinePaymentEnabled': enabled,
      'gcashNumber': gcashNumber.trim(),
    });
  }

  @override
  Future<void> uploadGcashReceipt(
    String orderId, {
    required String receiptBase64,
    String referenceNumber = '',
  }) async {
    await _orders.doc(orderId).update({
      'gcashReceiptBase64': receiptBase64,
      'gcashReferenceNumber': referenceNumber.trim(),
      'gcashReceiptUploadedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> assignEmployee(
    String orderId, {
    required String employeeId,
    required String employeeName,
    required String employeeEmail,
  }) async {
    await _orders.doc(orderId).update({
      'assignedEmployeeId': employeeId.trim(),
      'assignedEmployeeName': employeeName.trim(),
      'assignedEmployeeEmail': employeeEmail.trim().toLowerCase(),
    });
  }
}
