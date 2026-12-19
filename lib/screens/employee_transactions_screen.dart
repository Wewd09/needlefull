import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/order_service.dart';
import 'admin_transactions_tab.dart';

/// Staff transactions screen backed by live Firestore orders assigned to this tailor.
class EmployeeTransactionsScreen extends StatelessWidget {
  final OrderBackend? orderBackend;
  final String? employeeEmail;

  const EmployeeTransactionsScreen({
    super.key,
    this.orderBackend,
    this.employeeEmail,
  });

  @override
  Widget build(BuildContext context) {
    final email = (employeeEmail ?? AuthService.currentEmail ?? '').trim();
    return Scaffold(
      appBar: AppBar(title: const Text('Transactions')),
      body: AdminTransactionsTab(
        orderBackend: orderBackend,
        employeeEmail: email,
      ),
    );
  }
}
