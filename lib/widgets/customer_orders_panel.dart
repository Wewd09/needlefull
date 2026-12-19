import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/customer_order.dart';
import '../services/order_service.dart';
import '../screens/create_order_screen.dart';

class CustomerOrdersPanel extends StatefulWidget {
  final String customerEmail;
  final CustomerOrderStreamFactory? streamFactory;

  const CustomerOrdersPanel({
    super.key,
    required this.customerEmail,
    this.streamFactory,
  });

  @override
  State<CustomerOrdersPanel> createState() => _CustomerOrdersPanelState();
}

class _CustomerOrdersPanelState extends State<CustomerOrdersPanel> {
  late Stream<List<CustomerOrder>> _orders;

  @override
  void initState() {
    super.initState();
    _orders = _watchOrders();
  }

  @override
  void didUpdateWidget(covariant CustomerOrdersPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.customerEmail != widget.customerEmail ||
        oldWidget.streamFactory != widget.streamFactory) {
      _orders = _watchOrders();
    }
  }

  Stream<List<CustomerOrder>> _watchOrders() =>
      widget.streamFactory?.call(widget.customerEmail) ??
      OrderService.watchCustomerOrders(widget.customerEmail);

  void _createOrder() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const CreateOrderScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<CustomerOrder>>(
      stream: _orders,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          final error = snapshot.error;
          final message =
              error is FirebaseException && error.code == 'permission-denied'
              ? 'You do not have permission to view these orders. Check the '
                    'Firestore orders rules.'
              : 'Could not load your orders. Please try again.';
          return _panel(
            context,
            child: Text(
              message,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return _panel(
            context,
            child: const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(),
              ),
            ),
          );
        }

        final orders = snapshot.data ?? const <CustomerOrder>[];
        return _panel(
          context,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (orders.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Column(
                    children: [
                      Icon(
                        Icons.checkroom_outlined,
                        size: 36,
                        color: Theme.of(context).colorScheme.outline,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'No orders assigned to ${widget.customerEmail} yet.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else
                for (var index = 0; index < orders.length; index++) ...[
                  _orderTile(context, orders[index]),
                  if (index < orders.length - 1) const Divider(height: 16),
                ],
              const SizedBox(height: 12),
              SizedBox(
                height: 54,
                child: FilledButton.icon(
                  onPressed: _createOrder,
                  icon: const Icon(Icons.add),
                  label: const Text('Create an order'),
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _panel(BuildContext context, {required Widget child}) {
    return Card(
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }

  Widget _orderTile(BuildContext context, CustomerOrder order) {
    final theme = Theme.of(context);
    final serviceLabel = order.serviceType.isEmpty
        ? 'Service not specified'
        : '${order.serviceType[0].toUpperCase()}'
              '${order.serviceType.substring(1)}';
    final priorityLabel =
        '${order.priority[0].toUpperCase()}${order.priority.substring(1)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.checkroom_outlined, color: theme.colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(order.itemName, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(serviceLabel, style: theme.textTheme.bodySmall),
                  Text(
                    'Needed by ${MaterialLocalizations.of(context).formatMediumDate(order.dueDate)}',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (order.createdAt != null)
                    Text(
                      'Created ${MaterialLocalizations.of(context).formatMediumDate(order.createdAt!)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  if (order.notes.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Notes: ${order.notes}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Chip(label: Text(priorityLabel)),
          ],
        ),
      ],
    );
  }
}
