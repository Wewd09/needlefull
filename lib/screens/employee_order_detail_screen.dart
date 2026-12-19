import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/customer_order.dart';
import '../services/order_service.dart';
import '../widgets/ui_bits.dart';

/// Staff order detail screen with GCash online payment enablement.
class EmployeeOrderDetailScreen extends StatefulWidget {
  final CustomerOrder initialOrder;
  final OrderBackend? orderBackend;

  const EmployeeOrderDetailScreen({
    super.key,
    required this.initialOrder,
    this.orderBackend,
  });

  @override
  State<EmployeeOrderDetailScreen> createState() =>
      _EmployeeOrderDetailScreenState();
}

class _EmployeeOrderDetailScreenState extends State<EmployeeOrderDetailScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _gcashCtrl;
  late bool _enabled;
  bool _saving = false;
  bool _dirty = false;

  OrderBackend get _backend =>
      widget.orderBackend ?? FirebaseOrderBackend.instance;

  @override
  void initState() {
    super.initState();
    _enabled = widget.initialOrder.onlinePaymentEnabled;
    _gcashCtrl = TextEditingController(text: widget.initialOrder.gcashNumber);
  }

  @override
  void dispose() {
    _gcashCtrl.dispose();
    super.dispose();
  }

  Future<void> _savePaymentSettings() async {
    if (_saving) return;
    if (_enabled && !_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      await _backend.updateStaffOnlinePayment(
        widget.initialOrder.id,
        enabled: _enabled,
        gcashNumber: _gcashCtrl.text.trim(),
      );
      _dirty = false;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _enabled
                ? 'Online payment enabled for this order.'
                : 'Online payment disabled for this order.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save payment settings: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return StreamBuilder<CustomerOrder?>(
      stream: _backend.watchOrder(widget.initialOrder.id),
      initialData: widget.initialOrder,
      builder: (context, snapshot) {
        final order = snapshot.data ?? widget.initialOrder;
        if (!_dirty) {
          _enabled = order.onlinePaymentEnabled;
          if (_gcashCtrl.text != order.gcashNumber) {
            _gcashCtrl.text = order.gcashNumber;
          }
        }

        return Scaffold(
          appBar: AppBar(title: Text(order.itemName)),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  TagChip(order.status),
                  const SizedBox(width: 8),
                  TagChip(
                    '${order.priority[0].toUpperCase()}${order.priority.substring(1)} priority',
                    filled: false,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                order.itemName,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Customer: ${order.customerEmail}',
                style: theme.textTheme.bodyMedium,
              ),
              Text(
                '${order.serviceType} • Due ${_formatDate(order.dueDate)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (order.notes.isNotEmpty) ...[
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionLabel('Customer notes'),
                        Text(order.notes),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (order.onlinePaymentRequested)
                Card(
                  color: theme.colorScheme.secondaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Icon(
                          Icons.notifications_active_outlined,
                          color: theme.colorScheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Customer requested online payment for this order.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              const SectionLabel('Online payment settings (Staff)'),
              if (!order.onlinePaymentRequested && !order.onlinePaymentEnabled)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Customer has not requested online payment for this order (cash payment).',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                )
              else
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SwitchListTile(
                            key: const ValueKey(
                              'staff-enable-online-payment-switch',
                            ),
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'Enable online payment for this order',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: const Text(
                              'Allows the customer to see the GCash number and upload a receipt photo.',
                            ),
                            value: _enabled,
                            onChanged: (value) => setState(() {
                              _dirty = true;
                              _enabled = value;
                            }),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            key: const ValueKey('staff-gcash-number-field'),
                            controller: _gcashCtrl,
                            keyboardType: TextInputType.phone,
                            onChanged: (_) => _dirty = true,
                            decoration: const InputDecoration(
                              labelText: 'GCash number for this transaction',
                              hintText: 'e.g. 0917 123 4567',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) {
                              if (_enabled &&
                                  (v == null || v.trim().isEmpty)) {
                                return 'Enter the GCash number for this transaction';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            key: const ValueKey('staff-save-payment-button'),
                            onPressed: _saving ? null : _savePaymentSettings,
                            child: Text(
                              _saving ? 'Saving...' : 'Save payment settings',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (order.hasGcashReceipt) ...[
                const SizedBox(height: 16),
                const SectionLabel('Customer GCash receipt'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (order.gcashReferenceNumber.isNotEmpty) ...[
                          Text(
                            'Reference #: ${order.gcashReferenceNumber}',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: _StaffReceiptPreview(
                            base64Data: order.gcashReceiptBase64,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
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
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }
}

class _StaffReceiptPreview extends StatelessWidget {
  final String base64Data;

  const _StaffReceiptPreview({required this.base64Data});

  @override
  Widget build(BuildContext context) {
    try {
      return Image.memory(
        base64Decode(base64Data),
        height: 220,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const Text('Receipt photo attached'),
      );
    } catch (_) {
      return const Text('Receipt photo attached');
    }
  }
}
