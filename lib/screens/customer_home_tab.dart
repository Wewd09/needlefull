import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/customer_order.dart';
import '../services/chat_service.dart';
import '../services/order_service.dart';
import '../widgets/customer_orders_panel.dart';
import '../widgets/ui_bits.dart';
import 'create_order_screen.dart';
import 'customer_order_payment_screen.dart';
import 'messages_screen.dart';

/// Shop Customer dashboard backed by live Firestore orders and chat.
class CustomerHomeTab extends StatelessWidget {
  final AppUser user;
  final CustomerOrderStreamFactory? orderStreamFactory;
  final OrderBackend? orderBackend;
  final ChatBackend? chatBackend;

  const CustomerHomeTab({
    super.key,
    required this.user,
    this.orderStreamFactory,
    this.orderBackend,
    this.chatBackend,
  });

  void _openMessages(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Messages')),
          body: MessagesScreen(
            currentUser: user,
            heading: 'Messages',
            subtitle: 'Chat with tailors and members.',
            chatBackend: chatBackend,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final firstName = (user.displayName ?? '').trim().isNotEmpty
        ? user.displayName!.trim().split(' ').first
        : 'Customer';
    final now = DateTime.now();
    final ordersStream = orderStreamFactory != null
        ? orderStreamFactory!(user.email)
        : (orderBackend ?? FirebaseOrderBackend.instance)
            .watchCustomerOrders(user.email);

    return StreamBuilder<List<CustomerOrder>>(
      stream: ordersStream,
      builder: (context, snapshot) {
        final orders = snapshot.data ?? const <CustomerOrder>[];
        final assignedOrder =
            orders.where((o) => o.isAssigned).firstOrNull;
        final onlineReadyOrder =
            orders.where((o) => o.onlinePaymentEnabled).firstOrNull;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            GreetingHeader(
              greeting: _greeting(now),
              name: firstName,
              date: _formatFullDate(now),
            ),
            const SizedBox(height: 16),
            const SectionLabel('My current order'),
            CustomerOrdersPanel(
              customerEmail: user.email,
              streamFactory: orderStreamFactory,
            ),
            const SizedBox(height: 16),
            if (onlineReadyOrder != null) ...[
              const SectionLabel('Online payment ready'),
              Card(
                color: theme.colorScheme.primaryContainer,
                child: ListTile(
                  leading: const Icon(Icons.account_balance_wallet_outlined),
                  title: Text(
                    onlineReadyOrder.itemName,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    onlineReadyOrder.gcashNumber.isNotEmpty
                        ? 'GCash: ${onlineReadyOrder.gcashNumber}'
                        : 'Tap to view GCash payment details',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CustomerOrderPaymentScreen(
                        initialOrder: onlineReadyOrder,
                        orderBackend: orderBackend,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            const SectionLabel('Assigned tailor'),
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  child: Text(
                    assignedOrder != null &&
                            assignedOrder.assignedEmployeeName.isNotEmpty
                        ? assignedOrder.assignedEmployeeName[0].toUpperCase()
                        : '?',
                  ),
                ),
                title: Text(
                  assignedOrder != null
                      ? assignedOrder.assignedEmployeeName
                      : 'Not assigned yet',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  assignedOrder != null
                      ? 'Handling: ${assignedOrder.itemName}'
                      : 'A manager will assign a tailor to your order.',
                ),
                trailing: FilledButton.tonal(
                  onPressed: () => _openMessages(context),
                  child: const Text('Messages'),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const CreateOrderScreen(),
                      ),
                    ),
                    icon: const Icon(Icons.add),
                    label: const Text('New order'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _openMessages(context),
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: const Text('Chat'),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  static String _greeting(DateTime dt) {
    if (dt.hour < 12) return 'Good morning';
    if (dt.hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  static String _formatFullDate(DateTime dt) {
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${weekdays[dt.weekday - 1]}, ${dt.day} ${months[dt.month - 1]}';
  }
}
