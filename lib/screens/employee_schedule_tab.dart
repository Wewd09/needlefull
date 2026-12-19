import 'package:flutter/material.dart';

import '../models/customer_order.dart';
import '../models/team_member.dart';
import '../services/order_service.dart';
import '../services/team_service.dart';
import '../widgets/ui_bits.dart';
import 'employee_order_detail_screen.dart';

/// Staff Schedule tab backed by live shift status and assigned order due dates.
class EmployeeScheduleTab extends StatelessWidget {
  final String employeeEmail;
  final OrderBackend? orderBackend;
  final TeamBackend? teamBackend;

  const EmployeeScheduleTab({
    super.key,
    required this.employeeEmail,
    this.orderBackend,
    this.teamBackend,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final startOfWeek = today.subtract(Duration(days: now.weekday - 1));
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    final orders = orderBackend ?? FirebaseOrderBackend.instance;
    final team = teamBackend ?? FirebaseTeamBackend.instance;
    final myEmail = employeeEmail.trim().toLowerCase();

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

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text('My schedule', style: theme.textTheme.titleLarge),
                Text(
                  'Your shift status & assigned order due dates',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Text(
                  _monthYear(now),
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        for (var i = 0; i < 7; i++)
                          Builder(
                            builder: (context) {
                              final dayDate =
                                  startOfWeek.add(Duration(days: i));
                              final isToday = dayDate == today;
                              return Column(
                                children: [
                                  Text(days[i],
                                      style: theme.textTheme.labelSmall),
                                  const SizedBox(height: 4),
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor: isToday
                                        ? theme.colorScheme.primary
                                        : Colors.transparent,
                                    child: Text(
                                      '${dayDate.day}',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: isToday
                                            ? theme.colorScheme.onPrimary
                                            : theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SectionLabel('My shift today'),
                    TagChip(
                      onShift ? 'On shift' : 'Off duty',
                      filled: onShift,
                    ),
                  ],
                ),
                Card(
                  child: ListTile(
                    title: Text(
                      me?.jobTitle ?? 'Tailor',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      onShift
                          ? 'Scheduled on shift today'
                          : 'Currently marked off duty',
                    ),
                    trailing: Text(
                      _shortDate(now),
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const SectionLabel('Assigned order deadlines'),
                if (assigned.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'No assigned order deadlines yet.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  )
                else
                  Card(
                    child: Column(
                      children: [
                        for (int i = 0; i < assigned.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          Builder(
                            builder: (context) {
                              final o = assigned[i];
                              return ListTile(
                                leading: CircleAvatar(
                                  radius: 20,
                                  backgroundColor:
                                      theme.colorScheme.primaryContainer,
                                  child: Text(
                                    _shortDate(o.dueDate),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                ),
                                title: Text(
                                  o.itemName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  '${o.customerEmail} • ${o.serviceType}',
                                ),
                                trailing: TagChip(o.priority, filled: false),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => EmployeeOrderDetailScreen(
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
              ],
            );
          },
        );
      },
    );
  }

  static String _monthYear(DateTime dt) {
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
    return '${months[dt.month - 1]} ${dt.year}';
  }

  static String _shortDate(DateTime dt) {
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
