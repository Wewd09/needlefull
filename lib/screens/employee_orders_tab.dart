import 'package:flutter/material.dart';

import '../models/customer_order.dart';
import '../services/auth_service.dart';
import '../services/order_service.dart';
import '../widgets/ui_bits.dart';
import 'employee_order_detail_screen.dart';

enum _EmployeeOrderFilter { all, paymentRequests, onlineEnabled }

/// "My orders" tab — shows only orders assigned to the signed-in tailor.
class EmployeeOrdersTab extends StatefulWidget {
  final OrderBackend? orderBackend;
  final String? employeeEmail;

  const EmployeeOrdersTab({
    super.key,
    this.orderBackend,
    this.employeeEmail,
  });

  @override
  State<EmployeeOrdersTab> createState() => _EmployeeOrdersTabState();
}

class _EmployeeOrdersTabState extends State<EmployeeOrdersTab> {
  _EmployeeOrderFilter _filter = _EmployeeOrderFilter.all;

  OrderBackend get _backend =>
      widget.orderBackend ?? FirebaseOrderBackend.instance;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final myEmail = (widget.employeeEmail ?? AuthService.currentEmail ?? '')
        .trim()
        .toLowerCase();

    return StreamBuilder<List<CustomerOrder>>(
      stream: _backend.watchEmployeeOrders(myEmail),
      builder: (context, snapshot) {
        final assignedOrders = snapshot.data ?? const <CustomerOrder>[];
        final requestCount =
            assignedOrders.where((o) => o.onlinePaymentRequested).length;
        final enabledCount =
            assignedOrders.where((o) => o.onlinePaymentEnabled).length;

        final filtered = assignedOrders.where((o) {
          switch (_filter) {
            case _EmployeeOrderFilter.all:
              return true;
            case _EmployeeOrderFilter.paymentRequests:
              return o.onlinePaymentRequested;
            case _EmployeeOrderFilter.onlineEnabled:
              return o.onlinePaymentEnabled;
          }
        }).toList();

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('My orders', style: theme.textTheme.titleLarge),
            Text(
              'Only orders assigned to you are shown here.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text('All (${assignedOrders.length})'),
                  selected: _filter == _EmployeeOrderFilter.all,
                  onSelected: (_) =>
                      setState(() => _filter = _EmployeeOrderFilter.all),
                ),
                ChoiceChip(
                  label: Text('Payment requests ($requestCount)'),
                  selected: _filter == _EmployeeOrderFilter.paymentRequests,
                  onSelected: (_) => setState(
                    () => _filter = _EmployeeOrderFilter.paymentRequests,
                  ),
                ),
                ChoiceChip(
                  label: Text('GCash enabled ($enabledCount)'),
                  selected: _filter == _EmployeeOrderFilter.onlineEnabled,
                  onSelected: (_) => setState(
                    () => _filter = _EmployeeOrderFilter.onlineEnabled,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (snapshot.hasError)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Could not load orders.\n${snapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else if (!snapshot.hasData)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (filtered.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(
                        Icons.checkroom_outlined,
                        size: 40,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'No orders found',
                        style: theme.textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
              )
            else
              Card(
                child: Column(
                  children: [
                    for (int i = 0; i < filtered.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _EmployeeOrderTile(
                        order: filtered[i],
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => EmployeeOrderDetailScreen(
                              initialOrder: filtered[i],
                              orderBackend: widget.orderBackend,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _EmployeeOrderTile extends StatelessWidget {
  final CustomerOrder order;
  final VoidCallback onTap;

  const _EmployeeOrderTile({
    required this.order,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final String badge;
    final bool filled;
    if (order.hasGcashReceipt) {
      badge = 'Receipt uploaded';
      filled = true;
    } else if (order.onlinePaymentEnabled) {
      badge = 'GCash enabled';
      filled = true;
    } else if (order.onlinePaymentRequested) {
      badge = 'Online requested';
      filled = false;
    } else {
      badge = order.status;
      filled = false;
    }

    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        child: Text(
          order.customerEmail.isNotEmpty
              ? order.customerEmail[0].toUpperCase()
              : '?',
        ),
      ),
      title: Text(
        order.itemName,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${order.customerEmail} • ${order.serviceType}'
        '${order.isAssigned ? '\nTailor: ${order.assignedEmployeeName}' : ''}',
      ),
      isThreeLine: order.isAssigned,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TagChip(badge, filled: filled),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}
