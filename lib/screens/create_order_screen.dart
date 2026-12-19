import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/order_service.dart';

class CreateOrderScreen extends StatefulWidget {
  const CreateOrderScreen({super.key});

  @override
  State<CreateOrderScreen> createState() => _CreateOrderScreenState();
}

class _CreateOrderScreenState extends State<CreateOrderScreen> {
  static const _serviceLabels = {
    'alteration': 'Alteration',
    'custom tailoring': 'Custom tailoring',
    'repair': 'Repair',
    'consultation': 'Consultation',
  };
  static const _priorities = ['low', 'normal', 'high'];

  final _formKey = GlobalKey<FormState>();
  final _itemNameController = TextEditingController();
  final _notesController = TextEditingController();
  String? _serviceType;
  String _priority = 'normal';
  DateTime? _dueDate;
  bool _saving = false;

  @override
  void dispose() {
    _itemNameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate(FormFieldState<DateTime> field) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selected = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? today.add(const Duration(days: 7)),
      firstDate: today,
      lastDate: DateTime(today.year + 10),
    );
    if (selected == null || !mounted) return;
    setState(() => _dueDate = selected);
    field.didChange(selected);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final dueDate = _dueDate;
    if (dueDate == null) return;

    setState(() => _saving = true);
    try {
      await OrderService.createCustomerOrder(
        itemName: _itemNameController.text,
        serviceType: _serviceType!,
        dueDate: dueDate,
        priority: _priority,
        notes: _notesController.text,
      );
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Order created successfully.')),
      );
    } on AuthException catch (e) {
      _showError(e.message);
    } on FirebaseException catch (e) {
      _showError(
        e.code == 'permission-denied'
            ? 'Order could not be saved. Check the Firestore orders rules.'
            : 'Order could not be saved. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Create order')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Tell us what you need',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  'Your order will be linked to your signed-in email.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _itemNameController,
                  maxLength: 120,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Tailor-made item name',
                    hintText: 'e.g. Linen jacket',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Enter an item name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _serviceType,
                  decoration: const InputDecoration(
                    labelText: 'Type of service',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final entry in _serviceLabels.entries)
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                  ],
                  onChanged: (value) => setState(() => _serviceType = value),
                  validator: (value) =>
                      value == null ? 'Choose a service type' : null,
                ),
                const SizedBox(height: 16),
                FormField<DateTime>(
                  validator: (value) =>
                      value == null ? 'Choose when the order is needed' : null,
                  builder: (field) => InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Needed by',
                      errorText: field.errorText,
                      border: const OutlineInputBorder(),
                    ),
                    child: InkWell(
                      onTap: _saving ? null : () => _pickDueDate(field),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_today_outlined),
                            const SizedBox(width: 12),
                            Text(
                              _dueDate == null
                                  ? 'Select a finish date'
                                  : MaterialLocalizations.of(context)
                                        .formatMediumDate(_dueDate!),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _priority,
                  decoration: const InputDecoration(
                    labelText: 'Priority',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final priority in _priorities)
                      DropdownMenuItem(
                        value: priority,
                        child: Text(
                          '${priority[0].toUpperCase()}${priority.substring(1)}',
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _priority = value);
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _notesController,
                  maxLength: 2000,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Notes',
                    hintText: 'Add details or special instructions',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'The order creation date will be recorded automatically.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  key: const ValueKey('create-order-submit'),
                  onPressed: _saving ? null : _submit,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check),
                  label: Text(_saving ? 'Saving order...' : 'Create order'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
