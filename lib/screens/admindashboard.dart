import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/chat_service.dart';
import '../services/order_service.dart';
import '../services/product_service.dart';
import '../services/team_service.dart';
import '../widgets/app_shell.dart';
import 'admin_home_tab.dart';
import 'admin_orders_tab.dart';
import 'admin_team_tab.dart';
import 'admin_transactions_tab.dart';
import 'messages_screen.dart';
import 'products_tab.dart';

/// Shop Manager shell: Dashboard / Orders / Products / Transactions / Team / Messages.
class AdminDashboard extends StatelessWidget {
  final AppUser user;
  final ChatBackend? chatBackend;
  final TeamBackend? teamBackend;
  final OrderBackend? orderBackend;
  final ProductBackend? productBackend;

  const AdminDashboard({
    super.key,
    required this.user,
    this.chatBackend,
    this.teamBackend,
    this.orderBackend,
    this.productBackend,
  });

  @override
  Widget build(BuildContext context) {
    return AppShell(
      user: user,
      title: 'Needlefull / Shop Manager',
      subtitle: 'Manager',
      tabs: [
        NavTab(
            icon: Icons.dashboard_outlined,
            label: 'Dashboard',
            screen: AdminHomeTab(
              user: user,
              orderBackend: orderBackend,
              teamBackend: teamBackend,
              chatBackend: chatBackend,
            )),
        NavTab(
            icon: Icons.checkroom_outlined,
            label: 'Orders',
            screen: AdminOrdersTab(
              orderBackend: orderBackend,
              teamBackend: teamBackend,
            )),
        NavTab(
            icon: Icons.storefront_outlined,
            label: 'Products',
            screen: ProductsTab(
              isAdmin: true,
              productBackend: productBackend,
            )),
        NavTab(
            icon: Icons.receipt_long_outlined,
            label: 'Transactions',
            screen: AdminTransactionsTab(orderBackend: orderBackend)),
        NavTab(
            icon: Icons.groups_outlined,
            label: 'Team',
            screen: AdminTeamTab(teamBackend: teamBackend)),
        NavTab(
            icon: Icons.chat_bubble_outline,
            label: 'Messages',
            screen: MessagesScreen(
                currentUser: user,
                heading: 'Messages',
                subtitle: 'Chat with customers and staff.',
                chatBackend: chatBackend)),
      ],
    );
  }
}
