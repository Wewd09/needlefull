import 'package:flutter/material.dart';

import '../models/customer_order.dart';
import '../services/order_service.dart';
import '../widgets/ui_bits.dart';
import 'customer_order_payment_screen.dart';

enum _PaymentFilter { all, onlineEnabled, requested }

/// Customer Payments tab: lists all orders made by the customer so they can
/// inspect order details, request online payment, view GCash numbers, and
/// upload GCash reference photos.
class CustomerPaymentsTab extends StatefulWidget {
  final String customerEmail;
  final OrderBackend? orderBackend;
  final Future<String?> Function()? onPickReceiptBase64;

  const CustomerPaymentsTab({
    super.key,
    required this.customerEmail,
    this.orderBackend,
    this.onPickReceiptBase64,
  });

  @override
  State<CustomerPaymentsTab> createState() => _CustomerPaymentsTabState();
}

class _CustomerPaymentsTabState extends State<CustomerPaymentsTab> {
  final _searchCtrl = TextEditingController();
  _PaymentFilter _filter = _PaymentFilter.all;

  OrderBackend get _backend =>
      widget.orderBackend ?? FirebaseOrderBackend.instance;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _searchCtrl.text.trim().toLowerCase();

    return StreamBuilder<List<CustomerOrder>>(
      stream: _backend.watchCustomerOrders(widget.customerEmail),
      builder: (context, snapshot) {
        final orders = snapshot.data ?? const <CustomerOrder>[];
        final enabledCount =
            orders.where((o) => o.onlinePaymentEnabled).length;
        final requestedCount =
            orders.where((o) => o.onlinePaymentRequested).length;

        final filtered = orders.where((o) {
          if (_filter == _PaymentFilter.onlineEnabled &&
              !o.onlinePaymentEnabled) {
            return false;
          }
          if (_filter == _PaymentFilter.requested &&
              !o.onlinePaymentRequested) {
            return false;
          }
          if (query.isEmpty) return true;
          return o.itemName.toLowerCase().contains(query) ||
              o.serviceType.toLowerCase().contains(query) ||
              o.status.toLowerCase().contains(query);
        }).toList();

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Payments', style: theme.textTheme.titleLarge),
            Text(
              'Select an order to view details and payment options.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: StatCard(
                    value: '${orders.length}',
                    label: 'Your orders',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: StatCard(
                    value: '$enabledCount',
                    label: 'Online pay ready',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search your orders',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text('All (${orders.length})'),
                  selected: _filter == _PaymentFilter.all,
                  onSelected: (_) =>
                      setState(() => _filter = _PaymentFilter.all),
                ),
                ChoiceChip(
                  label: Text('Online enabled ($enabledCount)'),
                  selected: _filter == _PaymentFilter.onlineEnabled,
                  onSelected: (_) =>
                      setState(() => _filter = _PaymentFilter.onlineEnabled),
                ),
                ChoiceChip(
                  label: Text('Requested ($requestedCount)'),
                  selected: _filter == _PaymentFilter.requested,
                  onSelected: (_) =>
                      setState(() => _filter = _PaymentFilter.requested),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (snapshot.hasError)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Could not load your orders.\n${snapshot.error}',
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
                        Icons.receipt_long_outlined,
                        size: 40,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        orders.isEmpty
                            ? 'No orders yet'
                            : 'No matching orders',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        orders.isEmpty
                            ? 'Create an order first to manage its payment options.'
                            : 'Try another search or filter.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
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
                      _CustomerPaymentOrderTile(
                        order: filtered[i],
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => CustomerOrderPaymentScreen(
                              initialOrder: filtered[i],
                              orderBackend: widget.orderBackend,
                              onPickReceiptBase64: widget.onPickReceiptBase64,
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

class _CustomerPaymentOrderTile extends StatelessWidget {
  final CustomerOrder order;
  final VoidCallback onTap;

  const _CustomerPaymentOrderTile({
    required this.order,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final String paymentStatus;
    final bool filled;
    if (order.hasGcashReceipt) {
      paymentStatus = 'Receipt uploaded';
      filled = true;
    } else if (order.onlinePaymentEnabled) {
      paymentStatus = 'GCash ready';
      filled = true;
    } else if (order.onlinePaymentRequested) {
      paymentStatus = 'Online requested';
      filled = false;
    } else {
      paymentStatus = 'Cash';
      filled = false;
    }

    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        child: Icon(
          order.onlinePaymentEnabled
              ? Icons.account_balance_wallet_outlined
              : Icons.checkroom_outlined,
          size: 20,
        ),
      ),
      title: Text(
        order.itemName,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${order.status} • ${_formatDate(order.dueDate)}',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TagChip(paymentStatus, filled: filled),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }

  static String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}';
  }
}
