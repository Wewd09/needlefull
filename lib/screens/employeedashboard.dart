import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/chat_service.dart';
import '../services/order_service.dart';
import '../services/team_service.dart';
import '../widgets/app_shell.dart';
import 'employee_home_tab.dart';
import 'employee_orders_tab.dart';
import 'employee_schedule_tab.dart';
import 'messages_screen.dart';

/// Shop Staff shell: Dashboard / My orders / Schedule / Messages.
class EmployeeDashboard extends StatelessWidget {
  final AppUser user;
  final ChatBackend? chatBackend;
  final OrderBackend? orderBackend;
  final TeamBackend? teamBackend;

  const EmployeeDashboard({
    super.key,
    required this.user,
    this.chatBackend,
    this.orderBackend,
    this.teamBackend,
  });

  @override
  Widget build(BuildContext context) {
    return AppShell(
      user: user,
      title: 'Needlefull / Shop Staff',
      subtitle: 'Staff',
      tabs: [
        NavTab(
            icon: Icons.dashboard_outlined,
            label: 'Dashboard',
            screen: EmployeeHomeTab(
              user: user,
              orderBackend: orderBackend,
              teamBackend: teamBackend,
              chatBackend: chatBackend,
            )),
        NavTab(
            icon: Icons.checkroom_outlined,
            label: 'My orders',
            screen: EmployeeOrdersTab(
              orderBackend: orderBackend,
              employeeEmail: user.email,
            )),
        NavTab(
            icon: Icons.calendar_month_outlined,
            label: 'Schedule',
            screen: EmployeeScheduleTab(
              employeeEmail: user.email,
              orderBackend: orderBackend,
              teamBackend: teamBackend,
            )),
        NavTab(
            icon: Icons.chat_bubble_outline,
            label: 'Messages',
            screen: MessagesScreen(
                currentUser: user,
                heading: 'Messages',
                subtitle: 'Chat with customers and team.',
                chatBackend: chatBackend)),
      ],
    );
  }
}
