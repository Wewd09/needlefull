import 'package:flutter/material.dart';

import '../models/customer_order.dart';
import '../models/team_member.dart';
import '../services/order_service.dart';
import '../services/team_service.dart';
import '../widgets/ui_bits.dart';

enum _AdminOrderFilter { all, unassigned, assigned }

/// Manager Orders & Tailor Assignment tab.
class AdminOrdersTab extends StatefulWidget {
  final OrderBackend? orderBackend;
  final TeamBackend? teamBackend;

  const AdminOrdersTab({
    super.key,
    this.orderBackend,
    this.teamBackend,
  });

  @override
  State<AdminOrdersTab> createState() => _AdminOrdersTabState();
}

class _AdminOrdersTabState extends State<AdminOrdersTab> {
  final _searchCtrl = TextEditingController();
  _AdminOrderFilter _filter = _AdminOrderFilter.all;

  OrderBackend get _orders =>
      widget.orderBackend ?? FirebaseOrderBackend.instance;

  TeamBackend get _team => widget.teamBackend ?? FirebaseTeamBackend.instance;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openAssignSheet(
    CustomerOrder order,
    List<TeamMember> employees,
    Map<String, int> orderCountsByEmail,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetCtx) => _AssignTailorSheet(
        order: order,
        employees: employees,
        orderCountsByEmail: orderCountsByEmail,
        onAssign: (employee) async {
          try {
            await _orders.assignEmployee(
              order.id,
              employeeId: employee.id,
              employeeName: employee.effectiveName,
              employeeEmail: employee.email,
            );
            if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Assigned ${order.itemName} to ${employee.effectiveName}',
                ),
              ),
            );
          } catch (e) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Could not assign tailor: $e')),
            );
          }
        },
        onUnassign: order.isAssigned
            ? () async {
                try {
                  await _orders.assignEmployee(
                    order.id,
                    employeeId: '',
                    employeeName: '',
                    employeeEmail: '',
                  );
                  if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Unassigned ${order.itemName}'),
                    ),
                  );
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Could not unassign tailor: $e')),
                  );
                }
              }
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _searchCtrl.text.trim().toLowerCase();

    return StreamBuilder<List<TeamMember>>(
      stream: _team.watchEmployees(),
      builder: (context, teamSnap) {
        final employees = teamSnap.data ?? const <TeamMember>[];

        return StreamBuilder<List<CustomerOrder>>(
          stream: _orders.watchAllOrders(),
          builder: (context, orderSnap) {
            final allOrders = orderSnap.data ?? const <CustomerOrder>[];
            final unassignedCount =
                allOrders.where((o) => !o.isAssigned).length;
            final assignedCount = allOrders.length - unassignedCount;

            final countsByEmail = <String, int>{};
            for (final o in allOrders) {
              final key = o.assignedEmployeeEmail.trim().toLowerCase();
              if (key.isNotEmpty) {
                countsByEmail[key] = (countsByEmail[key] ?? 0) + 1;
              }
            }

            final filtered = allOrders.where((o) {
              if (_filter == _AdminOrderFilter.unassigned && o.isAssigned) {
                return false;
              }
              if (_filter == _AdminOrderFilter.assigned && !o.isAssigned) {
                return false;
              }
              if (query.isEmpty) return true;
              return o.itemName.toLowerCase().contains(query) ||
                  o.customerEmail.toLowerCase().contains(query) ||
                  o.serviceType.toLowerCase().contains(query) ||
                  o.assignedEmployeeName.toLowerCase().contains(query);
            }).toList();

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text('Order assignment', style: theme.textTheme.titleLarge),
                Text(
                  'Assign tailors and staff to process customer orders.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: StatCard(
                        value: '${allOrders.length}',
                        label: 'Total orders',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StatCard(
                        value: '$unassignedCount',
                        label: 'Unassigned',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search by item, customer, or tailor',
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
                      selected: _filter == _AdminOrderFilter.all,
                      onSelected: (_) =>
                          setState(() => _filter = _AdminOrderFilter.all),
                    ),
                    ChoiceChip(
                      label: Text('Unassigned ($unassignedCount)'),
                      selected: _filter == _AdminOrderFilter.unassigned,
                      onSelected: (_) => setState(
                        () => _filter = _AdminOrderFilter.unassigned,
                      ),
                    ),
                    ChoiceChip(
                      label: Text('Assigned ($assignedCount)'),
                      selected: _filter == _AdminOrderFilter.assigned,
                      onSelected: (_) =>
                          setState(() => _filter = _AdminOrderFilter.assigned),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (orderSnap.hasError)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Could not load orders.\n${orderSnap.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                else if (!orderSnap.hasData)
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
                            Icons.assignment_outlined,
                            size: 40,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            allOrders.isEmpty
                                ? 'No customer orders yet'
                                : 'No matching orders',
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
                          _AdminOrderTile(
                            order: filtered[i],
                            onTap: () => _openAssignSheet(
                              filtered[i],
                              employees,
                              countsByEmail,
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
      },
    );
  }
}

class _AdminOrderTile extends StatelessWidget {
  final CustomerOrder order;
  final VoidCallback onTap;

  const _AdminOrderTile({
    required this.order,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final assignedLabel = order.isAssigned
        ? 'Tailor: ${order.assignedEmployeeName.isNotEmpty ? order.assignedEmployeeName : order.assignedEmployeeEmail}'
        : 'Unassigned';

    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        child: Icon(
          order.isAssigned
              ? Icons.person_outline
              : Icons.assignment_late_outlined,
          size: 20,
        ),
      ),
      title: Text(
        order.itemName,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${order.customerEmail} • ${order.serviceType}\nDue ${_formatDate(order.dueDate)}',
      ),
      isThreeLine: true,
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          TagChip(assignedLabel, filled: order.isAssigned),
          const SizedBox(height: 4),
          Text(
            order.isAssigned ? 'Reassign' : 'Assign',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
          ),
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

class _AssignTailorSheet extends StatelessWidget {
  final CustomerOrder order;
  final List<TeamMember> employees;
  final Map<String, int> orderCountsByEmail;
  final ValueChanged<TeamMember> onAssign;
  final VoidCallback? onUnassign;

  const _AssignTailorSheet({
    required this.order,
    required this.employees,
    required this.orderCountsByEmail,
    required this.onAssign,
    this.onUnassign,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (context, scrollCtrl) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Assign tailor',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  Text(
                    '${order.itemName} • ${order.customerEmail}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (order.notes.isNotEmpty)
                    Text(
                      order.notes,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: employees.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No employees found. Add employees in the Team tab first.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.all(16),
                      itemCount: employees.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final emp = employees[index];
                        final count =
                            orderCountsByEmail[emp.email.toLowerCase()] ?? 0;
                        final isCurrent = order.assignedEmployeeEmail
                                .toLowerCase() ==
                            emp.email.toLowerCase();

                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(child: Text(emp.initials)),
                          title: Text(
                            emp.effectiveName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${emp.jobTitle} • $count assigned ${count == 1 ? 'order' : 'orders'}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TagChip(
                                emp.onShift ? 'On shift' : 'Off duty',
                                filled: emp.onShift,
                              ),
                              if (isCurrent) ...[
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.check_circle,
                                  color: theme.colorScheme.primary,
                                ),
                              ],
                            ],
                          ),
                          onTap: () => onAssign(emp),
                        );
                      },
                    ),
            ),
            if (onUnassign != null)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: onUnassign,
                      child: const Text('Unassign current tailor'),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
