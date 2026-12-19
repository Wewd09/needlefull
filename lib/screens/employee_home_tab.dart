import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/chat_models.dart';
import '../models/customer_order.dart';
import '../models/team_member.dart';
import '../services/chat_service.dart';
import '../services/order_service.dart';
import '../services/team_service.dart';
import '../widgets/ui_bits.dart';
import 'employee_order_detail_screen.dart';
import 'employee_transactions_screen.dart';

/// Shop Staff dashboard backed by live Firestore orders, team shift status, and chat.
class EmployeeHomeTab extends StatelessWidget {
  final AppUser user;
  final OrderBackend? orderBackend;
  final TeamBackend? teamBackend;
  final ChatBackend? chatBackend;

  const EmployeeHomeTab({
    super.key,
    required this.user,
    this.orderBackend,
    this.teamBackend,
    this.chatBackend,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final firstName = (user.displayName ?? '').trim().isNotEmpty
        ? user.displayName!.trim().split(' ').first
        : 'Staff';
    final now = DateTime.now();
    final myEmail = user.email.trim().toLowerCase();

    final orders = orderBackend ?? FirebaseOrderBackend.instance;
    final team = teamBackend ?? FirebaseTeamBackend.instance;
    final chat = chatBackend ?? FirebaseChatBackend.instance;

    return StreamBuilder<List<TeamMember>>(
      stream: team.watchEmployees(),
      builder: (context, teamSnap) {
        final employees = teamSnap.data ?? const <TeamMember>[];
        final me = employees
            .where((e) => e.email.trim().toLowerCase() == myEmail)
            .firstOrNull;
        final onShift = me?.onShift ?? true;

        return StreamBuilder<List<CustomerOrder>>(
          stream: orders.watchEmployeeOrders(myEmail),
          builder: (context, orderSnap) {
            final assigned = (orderSnap.data ?? const <CustomerOrder>[])
                .toList()
              ..sort((a, b) => a.dueDate.compareTo(b.dueDate));

            final today = DateTime(now.year, now.month, now.day);
            final dueToday = assigned.where((o) {
              final d =
                  DateTime(o.dueDate.year, o.dueDate.month, o.dueDate.day);
              return d == today;
            }).length;

            final paymentRequests =
                assigned.where((o) => o.onlinePaymentRequested).length;

            return StreamBuilder<List<ChatConversation>>(
              stream: chat.watchUserConversations(user.uid),
              builder: (context, chatSnap) {
                final convs = chatSnap.data ?? const <ChatConversation>[];
                final unreadConvs =
                    convs.where((c) => c.unreadFor(user.uid) > 0).length;

                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        GreetingHeader(
                          greeting: _greeting(now),
                          name: firstName,
                          date: _formatFullDate(now),
                        ),
                        TagChip(
                          onShift ? 'On shift' : 'Off duty',
                          filled: onShift,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Let's make a great fit.",
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: StatCard(
                            value: '${assigned.length}',
                            label: 'Assigned orders',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: StatCard(
                            value: '$dueToday',
                            label: 'Due today',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: StatCard(
                            value: '$paymentRequests',
                            label: 'Pay requests',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => EmployeeTransactionsScreen(
                            employeeEmail: user.email,
                            orderBackend: orderBackend,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.payments_outlined),
                      label: const Text('View payment requests & receipts'),
                    ),
                    const SizedBox(height: 16),
                    const SectionLabel('My assigned orders'),
                    if (assigned.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            'No orders assigned to you yet.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      )
                    else
                      Card(
                        child: Column(
                          children: [
                            for (int i = 0;
                                i < assigned.take(5).length;
                                i++) ...[
                              if (i > 0) const Divider(height: 1),
                              Builder(
                                builder: (context) {
                                  final o = assigned[i];
                                  return ListTile(
                                    leading: CircleAvatar(
                                      child: Text(
                                        o.customerEmail.isNotEmpty
                                            ? o.customerEmail[0].toUpperCase()
                                            : '?',
                                      ),
                                    ),
                                    title: Text(
                                      o.itemName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${o.customerEmail} • Due ${_formatShortDate(o.dueDate)}',
                                    ),
                                    trailing: TagChip(o.status),
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            EmployeeOrderDetailScreen(
                                          initialOrder: o,
                                          orderBackend: orderBackend,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    const SizedBox(height: 16),
                    Card(
                      color: theme.colorScheme.primaryContainer,
                      child: ListTile(
                        leading: const Icon(Icons.chat_bubble_outline),
                        title: Text(
                          unreadConvs == 0
                              ? 'No unread messages'
                              : '$unreadConvs ${unreadConvs == 1 ? 'conversation needs' : 'conversations need'} a reply',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          'Open the Messages tab to reply to customers.',
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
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

  static String _formatShortDate(DateTime dt) {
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
    return '${months[dt.month - 1]} ${dt.day}';
  }
}
