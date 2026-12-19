import 'package:flutter/material.dart';

import '../services/order_service.dart';
import '../widgets/customer_orders_panel.dart';

/// Customer "My orders" tab.
class CustomerOrdersTab extends StatelessWidget {
  final String customerEmail;
  final CustomerOrderStreamFactory? orderStreamFactory;

  const CustomerOrdersTab({
    super.key,
    required this.customerEmail,
    this.orderStreamFactory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('My orders', style: theme.textTheme.titleLarge),
        Text(
          'All your tailoring orders in one place.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        CustomerOrdersPanel(
          customerEmail: customerEmail,
          streamFactory: orderStreamFactory,
        ),
      ],
    );
  }
}
