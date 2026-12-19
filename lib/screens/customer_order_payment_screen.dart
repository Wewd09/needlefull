import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../models/customer_order.dart';
import '../services/order_service.dart';
import '../widgets/ui_bits.dart';

/// Customer order details & GCash online payment options screen.
class CustomerOrderPaymentScreen extends StatefulWidget {
  final CustomerOrder initialOrder;
  final OrderBackend? orderBackend;
  final Future<String?> Function()? onPickReceiptBase64;

  const CustomerOrderPaymentScreen({
    super.key,
    required this.initialOrder,
    this.orderBackend,
    this.onPickReceiptBase64,
  });

  @override
  State<CustomerOrderPaymentScreen> createState() =>
      _CustomerOrderPaymentScreenState();
}

class _CustomerOrderPaymentScreenState
    extends State<CustomerOrderPaymentScreen> {
  final _refCtrl = TextEditingController();
  bool _togglingRequest = false;
  bool _uploadingReceipt = false;
  bool _initializedRef = false;

  OrderBackend get _backend =>
      widget.orderBackend ?? FirebaseOrderBackend.instance;

  @override
  void dispose() {
    _refCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleOnlinePaymentRequest(bool value) async {
    if (_togglingRequest) return;
    setState(() => _togglingRequest = true);
    try {
      await _backend.setOnlinePaymentRequested(widget.initialOrder.id, value);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update payment request: $e')),
      );
    } finally {
      if (mounted) setState(() => _togglingRequest = false);
    }
  }

  Future<String?> _pickImageAsBase64(ImageSource source) async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: source,
      maxWidth: 1024,
      imageQuality: 65,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    final encoded = base64Encode(bytes);
    if (encoded.length > 700000) {
      throw const FormatException(
        'Image is too large even after compression. Please pick a smaller screenshot.',
      );
    }
    return encoded;
  }

  Future<void> _uploadReceiptPhoto() async {
    if (_uploadingReceipt) return;

    String? base64Data;
    try {
      if (widget.onPickReceiptBase64 != null) {
        base64Data = await widget.onPickReceiptBase64!();
      } else {
        final source = await showModalBottomSheet<ImageSource>(
          context: context,
          builder: (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('Choose from gallery'),
                  onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: const Text('Take a photo'),
                  onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
                ),
              ],
            ),
          ),
        );
        if (source == null) return;
        base64Data = await _pickImageAsBase64(source);
      }

      if (base64Data == null || base64Data.isEmpty) return;

      setState(() => _uploadingReceipt = true);
      await _backend.uploadGcashReceipt(
        widget.initialOrder.id,
        receiptBase64: base64Data,
        referenceNumber: _refCtrl.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('GCash receipt photo uploaded.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not upload receipt: $e')),
      );
    } finally {
      if (mounted) setState(() => _uploadingReceipt = false);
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
        if (!_initializedRef && order.gcashReferenceNumber.isNotEmpty) {
          _refCtrl.text = order.gcashReferenceNumber;
          _initializedRef = true;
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
                '${_titleCase(order.serviceType)} • Due ${_formatDate(order.dueDate)}',
                style: theme.textTheme.bodyMedium?.copyWith(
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
                        const SectionLabel('Order notes'),
                        Text(order.notes),
                      ],
                    ),
                  ),
                ),
              ],
              if (!order.onlinePaymentEnabled) ...[
                const SizedBox(height: 20),
                const SectionLabel('Payment options'),
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        key: const ValueKey(
                          'customer-request-online-payment-switch',
                        ),
                        title: const Text(
                          'Request online payment for this order',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          order.onlinePaymentRequested
                              ? 'Online payment requested'
                              : 'Toggle on to request GCash payment from staff',
                        ),
                        value: order.onlinePaymentRequested,
                        onChanged: _togglingRequest
                            ? null
                            : _toggleOnlinePaymentRequest,
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            order.onlinePaymentRequested
                                ? 'Waiting for staff to enable online payment and provide a GCash number.'
                                : 'Default payment is cash in person. Toggle the switch above if you want to pay online via GCash.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (order.onlinePaymentEnabled) ...[
                const SizedBox(height: 16),
                Card(
                  color: theme.colorScheme.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.account_balance_wallet_outlined,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Online payment enabled (GCash)',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Send payment to this GCash number:',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: SelectableText(
                                order.gcashNumber.isNotEmpty
                                    ? order.gcashNumber
                                    : 'Number not provided yet',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: theme.colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                            if (order.gcashNumber.isNotEmpty)
                              IconButton(
                                tooltip: 'Copy GCash number',
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(text: order.gcashNumber),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('GCash number copied'),
                                    ),
                                  );
                                },
                                icon: Icon(
                                  Icons.copy,
                                  color: theme.colorScheme.onPrimaryContainer,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SectionLabel('GCash reference photo'),
                        TextField(
                          controller: _refCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Reference number (optional)',
                            hintText: 'e.g. 1234 567 890123',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (order.hasGcashReceipt) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: _ReceiptImagePreview(
                              base64Data: order.gcashReceiptBase64,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              const Icon(
                                Icons.check_circle,
                                color: Colors.green,
                                size: 18,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Reference photo uploaded',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: Colors.green.shade700,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                        ],
                        FilledButton.icon(
                          key: const ValueKey('upload-gcash-receipt-button'),
                          onPressed:
                              _uploadingReceipt ? null : _uploadReceiptPhoto,
                          icon: const Icon(Icons.upload_file_outlined),
                          label: Text(
                            _uploadingReceipt
                                ? 'Uploading...'
                                : order.hasGcashReceipt
                                    ? 'Replace GCash reference photo'
                                    : 'Upload GCash reference photo',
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

  static String _titleCase(String input) {
    if (input.isEmpty) return input;
    return input
        .split(' ')
        .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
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

class _ReceiptImagePreview extends StatelessWidget {
  final String base64Data;

  const _ReceiptImagePreview({required this.base64Data});

  @override
  Widget build(BuildContext context) {
    try {
      final bytes = base64Decode(base64Data);
      return Image.memory(
        bytes,
        height: 200,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const _BrokenReceiptBox(),
      );
    } catch (_) {
      return const _BrokenReceiptBox();
    }
  }
}

class _BrokenReceiptBox extends StatelessWidget {
  const _BrokenReceiptBox();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 100,
      alignment: Alignment.center,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Text('Receipt photo attached'),
    );
  }
}
