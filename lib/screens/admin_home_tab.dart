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

/// Shop Manager dashboard backed by live Firestore orders, team, and chat data.
class AdminHomeTab extends StatelessWidget {
  final AppUser user;
  final OrderBackend? orderBackend;
  final TeamBackend? teamBackend;
  final ChatBackend? chatBackend;

  const AdminHomeTab({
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
        : 'Manager';
    final now = DateTime.now();

    final orders = orderBackend ?? FirebaseOrderBackend.instance;
    final team = teamBackend ?? FirebaseTeamBackend.instance;
    final chat = chatBackend ?? FirebaseChatBackend.instance;

    return StreamBuilder<List<CustomerOrder>>(
      stream: orders.watchAllOrders(),
      builder: (context, orderSnap) {
        final allOrders = orderSnap.data ?? const <CustomerOrder>[];
        final unassignedCount = allOrders.where((o) => !o.isAssigned).length;
        final onlineRequests =
            allOrders.where((o) => o.onlinePaymentRequested).length;
        final receiptsCount =
            allOrders.where((o) => o.hasGcashReceipt).length;

        final today = DateTime(now.year, now.month, now.day);
        final dueSoon = allOrders.where((o) {
          final d = DateTime(o.dueDate.year, o.dueDate.month, o.dueDate.day);
          return !d.isBefore(today);
        }).toList()
          ..sort((a, b) => a.dueDate.compareTo(b.dueDate));

        return StreamBuilder<List<TeamMember>>(
          stream: team.watchEmployees(),
          builder: (context, teamSnap) {
            final employees = teamSnap.data ?? const <TeamMember>[];
            final onShiftCount = employees.where((e) => e.onShift).length;

            return StreamBuilder<List<ChatConversation>>(
              stream: chat.watchUserConversations(user.uid),
              builder: (context, chatSnap) {
                final convs = chatSnap.data ?? const <ChatConversation>[];
                final unreadConvs =
                    convs.where((c) => c.unreadFor(user.uid) > 0).length;

                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    GreetingHeader(
                      greeting: _greeting(now),
                      name: firstName,
                      date: _formatFullDate(now),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: StatCard(
                            value: '${allOrders.length}',
                            label: 'Total orders',
                            badge: unassignedCount > 0
                                ? '$unassignedCount unassigned'
                                : 'All assigned',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: StatCard(
                            value: '$onShiftCount/${employees.length}',
                            label: 'Staff on shift',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: StatCard(
                            value: '$onlineRequests',
                            label: 'Online pay requests',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: StatCard(
                            value: '$receiptsCount',
                            label: 'GCash receipts',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text('Upcoming orders', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 8),
                    if (dueSoon.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            allOrders.isEmpty
                                ? 'No customer orders yet.'
                                : 'No upcoming due dates.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      )
                    else
                      Card(
                        child: Column(
                          children: [
                            for (int i = 0;
                                i < dueSoon.take(5).length;
                                i++) ...[
                              if (i > 0) const Divider(height: 1),
                              Builder(
                                builder: (context) {
                                  final o = dueSoon[i];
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
                                      '${o.customerEmail} • ${o.isAssigned ? o.assignedEmployeeName : 'Unassigned'}',
                                    ),
                                    trailing: TagChip(
                                      _formatShortDate(o.dueDate),
                                      filled: o.isAssigned,
                                    ),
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
                              ? 'All messages caught up'
                              : '$unreadConvs ${unreadConvs == 1 ? 'conversation needs' : 'conversations need'} a reply',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text('Keep your customers and team in the loop.'),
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
