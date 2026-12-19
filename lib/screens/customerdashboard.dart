import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/chat_service.dart';
import '../services/order_service.dart';
import '../services/product_service.dart';
import '../widgets/app_shell.dart';
import 'customer_home_tab.dart';
import 'customer_orders_tab.dart';
import 'customer_payments_tab.dart';
import 'messages_screen.dart';
import 'products_tab.dart';

/// Shop Customer shell: Dashboard / Products / My orders / Payments / Messages.
class CustomerDashboard extends StatelessWidget {
  final AppUser user;
  final CustomerOrderStreamFactory? orderStreamFactory;
  final OrderBackend? orderBackend;
  final ChatBackend? chatBackend;
  final ProductBackend? productBackend;

  const CustomerDashboard({
    super.key,
    required this.user,
    this.orderStreamFactory,
    this.orderBackend,
    this.chatBackend,
    this.productBackend,
  });

  @override
  Widget build(BuildContext context) {
    return AppShell(
      user: user,
      title: 'Needlefull / Shop Customer',
      subtitle: 'Customer',
      tabs: [
        NavTab(
          icon: Icons.dashboard_outlined,
          label: 'Dashboard',
          screen: CustomerHomeTab(
            user: user,
            orderStreamFactory: orderStreamFactory,
            orderBackend: orderBackend,
            chatBackend: chatBackend,
          ),
        ),
        NavTab(
          icon: Icons.storefront_outlined,
          label: 'Products',
          screen: ProductsTab(
            isAdmin: false,
            productBackend: productBackend,
          ),
        ),
        NavTab(
          icon: Icons.checkroom_outlined,
          label: 'My orders',
          screen: CustomerOrdersTab(
            customerEmail: user.email,
            orderStreamFactory: orderStreamFactory,
          ),
        ),
        NavTab(
          icon: Icons.payments_outlined,
          label: 'Payments',
          screen: CustomerPaymentsTab(
            customerEmail: user.email,
            orderBackend: orderBackend,
          ),
        ),
        NavTab(
          icon: Icons.chat_bubble_outline,
          label: 'Messages',
          screen: MessagesScreen(
            currentUser: user,
            heading: 'Messages',
            subtitle: 'Chat with tailors and members.',
            chatBackend: chatBackend,
          ),
        ),
      ],
    );
  }
}
