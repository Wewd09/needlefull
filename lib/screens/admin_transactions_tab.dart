import 'package:flutter/material.dart';

import '../models/customer_order.dart';
import '../services/order_service.dart';
import '../widgets/ui_bits.dart';
import 'employee_order_detail_screen.dart';

enum _AdminTxFilter { all, receiptUploaded, gcashEnabled, requested }

/// Transactions tab backed by live order payment statuses in Firestore.
/// When [employeeEmail] is provided, only orders assigned to that tailor
/// are shown.
class AdminTransactionsTab extends StatefulWidget {
  final OrderBackend? orderBackend;
  final String? employeeEmail;

  const AdminTransactionsTab({
    super.key,
    this.orderBackend,
    this.employeeEmail,
  });

  @override
  State<AdminTransactionsTab> createState() => _AdminTransactionsTabState();
}

class _AdminTransactionsTabState extends State<AdminTransactionsTab> {
  final _searchCtrl = TextEditingController();
  _AdminTxFilter _filter = _AdminTxFilter.all;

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

    final stream = widget.employeeEmail != null
        ? _backend.watchEmployeeOrders(widget.employeeEmail!)
        : _backend.watchAllOrders();

    return StreamBuilder<List<CustomerOrder>>(
      stream: stream,
      builder: (context, snapshot) {
        final allOrders = snapshot.data ?? const <CustomerOrder>[];
        final receiptCount = allOrders.where((o) => o.hasGcashReceipt).length;
        final enabledCount =
            allOrders.where((o) => o.onlinePaymentEnabled).length;
        final requestedCount =
            allOrders.where((o) => o.onlinePaymentRequested).length;

        final filtered = allOrders.where((o) {
          switch (_filter) {
            case _AdminTxFilter.all:
              break;
            case _AdminTxFilter.receiptUploaded:
              if (!o.hasGcashReceipt) return false;
              break;
            case _AdminTxFilter.gcashEnabled:
              if (!o.onlinePaymentEnabled) return false;
              break;
            case _AdminTxFilter.requested:
              if (!o.onlinePaymentRequested) return false;
              break;
          }
          if (query.isEmpty) return true;
          return o.itemName.toLowerCase().contains(query) ||
              o.customerEmail.toLowerCase().contains(query) ||
              o.gcashNumber.toLowerCase().contains(query) ||
              o.gcashReferenceNumber.toLowerCase().contains(query);
        }).toList();

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Transactions', style: theme.textTheme.titleLarge),
            Text(
              'Track order payment requests, GCash numbers, and uploaded receipts.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: StatCard(
                    value: '$receiptCount',
                    label: 'Receipts uploaded',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: StatCard(
                    value: '$enabledCount',
                    label: 'GCash enabled',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: StatCard(
                    value: '$requestedCount',
                    label: 'Requested',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search customer, item, or reference #',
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
                  label: Text('All (${allOrders.length})'),
                  selected: _filter == _AdminTxFilter.all,
                  onSelected: (_) =>
                      setState(() => _filter = _AdminTxFilter.all),
                ),
                ChoiceChip(
                  label: Text('Receipts ($receiptCount)'),
                  selected: _filter == _AdminTxFilter.receiptUploaded,
                  onSelected: (_) =>
                      setState(() => _filter = _AdminTxFilter.receiptUploaded),
                ),
                ChoiceChip(
                  label: Text('GCash enabled ($enabledCount)'),
                  selected: _filter == _AdminTxFilter.gcashEnabled,
                  onSelected: (_) =>
                      setState(() => _filter = _AdminTxFilter.gcashEnabled),
                ),
                ChoiceChip(
                  label: Text('Requested ($requestedCount)'),
                  selected: _filter == _AdminTxFilter.requested,
                  onSelected: (_) =>
                      setState(() => _filter = _AdminTxFilter.requested),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (snapshot.hasError)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Could not load order transactions.\n${snapshot.error}',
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
                  child: Text(
                    allOrders.isEmpty
                        ? 'No order transactions yet.'
                        : 'No matching transactions.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              )
            else
              Card(
                child: Column(
                  children: [
                    for (int i = 0; i < filtered.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _TransactionOrderTile(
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

class _TransactionOrderTile extends StatelessWidget {
  final CustomerOrder order;
  final VoidCallback onTap;

  const _TransactionOrderTile({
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
      badge = 'Cash';
      filled = false;
    }

    final details = <String>[
      order.customerEmail,
      if (order.gcashNumber.isNotEmpty) 'GCash: ${order.gcashNumber}',
      if (order.gcashReferenceNumber.isNotEmpty)
        'Ref: ${order.gcashReferenceNumber}',
    ];

    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        child: Icon(
          order.hasGcashReceipt
              ? Icons.receipt_long
              : order.onlinePaymentEnabled
                  ? Icons.account_balance_wallet_outlined
                  : Icons.payments_outlined,
          size: 20,
        ),
      ),
      title: Text(
        order.itemName,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(details.join(' • ')),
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
