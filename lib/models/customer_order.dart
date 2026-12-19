import 'package:cloud_firestore/cloud_firestore.dart';

class CustomerOrder {
  final String id;
  final String customerEmail;
  final String itemName;
  final String serviceType;
  final DateTime dueDate;
  final String priority;
  final String notes;
  final String status;
  final DateTime? createdAt;
  final bool onlinePaymentRequested;
  final bool onlinePaymentEnabled;
  final String gcashNumber;
  final String gcashReceiptBase64;
  final String gcashReferenceNumber;
  final DateTime? gcashReceiptUploadedAt;
  final String assignedEmployeeId;
  final String assignedEmployeeName;
  final String assignedEmployeeEmail;

  const CustomerOrder({
    required this.id,
    required this.customerEmail,
    required this.itemName,
    required this.serviceType,
    required this.dueDate,
    required this.priority,
    required this.notes,
    this.status = 'Received',
    this.createdAt,
    this.onlinePaymentRequested = false,
    this.onlinePaymentEnabled = false,
    this.gcashNumber = '',
    this.gcashReceiptBase64 = '',
    this.gcashReferenceNumber = '',
    this.gcashReceiptUploadedAt,
    this.assignedEmployeeId = '',
    this.assignedEmployeeName = '',
    this.assignedEmployeeEmail = '',
  });

  bool get hasGcashReceipt => gcashReceiptBase64.isNotEmpty;

  bool get isAssigned =>
      assignedEmployeeId.isNotEmpty || assignedEmployeeEmail.isNotEmpty;

  CustomerOrder copyWith({
    String? status,
    bool? onlinePaymentRequested,
    bool? onlinePaymentEnabled,
    String? gcashNumber,
    String? gcashReceiptBase64,
    String? gcashReferenceNumber,
    DateTime? gcashReceiptUploadedAt,
    String? assignedEmployeeId,
    String? assignedEmployeeName,
    String? assignedEmployeeEmail,
  }) {
    return CustomerOrder(
      id: id,
      customerEmail: customerEmail,
      itemName: itemName,
      serviceType: serviceType,
      dueDate: dueDate,
      priority: priority,
      notes: notes,
      status: status ?? this.status,
      createdAt: createdAt,
      onlinePaymentRequested:
          onlinePaymentRequested ?? this.onlinePaymentRequested,
      onlinePaymentEnabled: onlinePaymentEnabled ?? this.onlinePaymentEnabled,
      gcashNumber: gcashNumber ?? this.gcashNumber,
      gcashReceiptBase64: gcashReceiptBase64 ?? this.gcashReceiptBase64,
      gcashReferenceNumber: gcashReferenceNumber ?? this.gcashReferenceNumber,
      gcashReceiptUploadedAt:
          gcashReceiptUploadedAt ?? this.gcashReceiptUploadedAt,
      assignedEmployeeId: assignedEmployeeId ?? this.assignedEmployeeId,
      assignedEmployeeName: assignedEmployeeName ?? this.assignedEmployeeName,
      assignedEmployeeEmail:
          assignedEmployeeEmail ?? this.assignedEmployeeEmail,
    );
  }

  factory CustomerOrder.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data() ?? const <String, dynamic>{};
    final dueDate = data['dueDate'];
    if (dueDate is! Timestamp) {
      throw const FormatException('Order is missing its needed-by date.');
    }

    return CustomerOrder(
      id: document.id,
      customerEmail: data['customerEmail'] as String? ?? '',
      itemName: data['itemName'] as String? ?? '',
      serviceType: data['serviceType'] as String? ?? '',
      dueDate: dueDate.toDate(),
      priority: data['priority'] as String? ?? 'normal',
      notes: data['notes'] as String? ?? '',
      status: (data['status'] as String?)?.trim().isNotEmpty == true
          ? (data['status'] as String).trim()
          : 'Received',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      onlinePaymentRequested: data['onlinePaymentRequested'] == true,
      onlinePaymentEnabled: data['onlinePaymentEnabled'] == true,
      gcashNumber: data['gcashNumber'] as String? ?? '',
      gcashReceiptBase64: data['gcashReceiptBase64'] as String? ?? '',
      gcashReferenceNumber: data['gcashReferenceNumber'] as String? ?? '',
      gcashReceiptUploadedAt:
          (data['gcashReceiptUploadedAt'] as Timestamp?)?.toDate(),
      assignedEmployeeId: data['assignedEmployeeId'] as String? ?? '',
      assignedEmployeeName: data['assignedEmployeeName'] as String? ?? '',
      assignedEmployeeEmail: data['assignedEmployeeEmail'] as String? ?? '',
    );
  }
}
