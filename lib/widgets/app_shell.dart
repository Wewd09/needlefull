import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../screens/edit_profile_screen.dart';
import '../services/auth_service.dart';
import '../services/theme_controller.dart';
import 'extravagant_background.dart';

class NavTab {
  final IconData icon;
  final String label;
  final Widget screen;

  const NavTab({
    required this.icon,
    required this.label,
    required this.screen,
  });
}

/// Role dashboard shell: AppBar with 3-line application menu on the upper left,
/// user profile picture on the upper right, and bottom navigation between tabs.
class AppShell extends StatefulWidget {
  final AppUser? user;
  final String title;
  final String subtitle;
  final List<NavTab> tabs;

  const AppShell({
    super.key,
    this.user,
    required this.title,
    required this.subtitle,
    required this.tabs,
  });

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  late AppUser? _currentUser;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.user != oldWidget.user) {
      _currentUser = widget.user;
    }
  }

  Future<void> _logout() async {
    await AuthService.signOut();
    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _openEditProfile() async {
    final user = _currentUser;
    if (user == null) return;
    final updated = await Navigator.of(context).push<AppUser>(
      MaterialPageRoute(
        builder: (_) => EditProfileScreen(user: user),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _currentUser = updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = _currentUser;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: Builder(
          builder: (ctx) => IconButton(
            key: const ValueKey('app-menu-button'),
            icon: const Icon(Icons.menu),
            tooltip: 'Application menu',
            onPressed: () => Scaffold.of(ctx).openDrawer(),
          ),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: theme.textTheme.titleMedium),
            Text(widget.subtitle, style: theme.textTheme.bodySmall),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: PopupMenuButton<String>(
              key: const ValueKey('app-profile-button'),
              tooltip: 'Account menu',
              offset: const Offset(0, 48),
              onSelected: (action) {
                switch (action) {
                  case 'edit':
                    _openEditProfile();
                    break;
                  case 'logout':
                    _logout();
                    break;
                }
              },
              itemBuilder: (ctx) => [
                if (user != null) ...[
                  PopupMenuItem<String>(
                    enabled: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.effectiveName,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        Text(
                          user.email,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                ],
                if (user != null)
                  const PopupMenuItem<String>(
                    key: ValueKey('profile-menu-edit'),
                    value: 'edit',
                    child: ListTile(
                      leading: Icon(Icons.manage_accounts_outlined),
                      title: Text('Edit profile & credentials'),
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                    ),
                  ),
                PopupMenuItem<String>(
                  key: const ValueKey('profile-menu-logout'),
                  value: 'logout',
                  child: ListTile(
                    leading: Icon(Icons.logout, color: theme.colorScheme.error),
                    title: Text(
                      'Log out',
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                  ),
                ),
              ],
              child: _HeaderAvatar(
                photoBase64: user?.photoBase64,
                initials: user?.initials ?? '?',
              ),
            ),
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                color: theme.colorScheme.primaryContainer,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _HeaderAvatar(
                      photoBase64: user?.photoBase64,
                      initials: user?.initials ?? '?',
                      radius: 28,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      user?.effectiveName ?? widget.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                    if (user != null)
                      Text(
                        user.email,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  children: [
                    for (int i = 0; i < widget.tabs.length; i++)
                      ListTile(
                        leading: Icon(widget.tabs[i].icon),
                        title: Text(widget.tabs[i].label),
                        selected: _index == i,
                        onTap: () {
                          setState(() => _index = i);
                          Navigator.of(context).pop();
                        },
                      ),
                    const Divider(),
                    ValueListenableBuilder<ThemeMode>(
                      valueListenable: ThemeController.instance,
                      builder: (context, mode, _) {
                        final isDark = mode == ThemeMode.dark;
                        return SwitchListTile(
                          key: const ValueKey('dark-mode-switch'),
                          secondary: Icon(
                            isDark
                                ? Icons.dark_mode_outlined
                                : Icons.light_mode_outlined,
                          ),
                          title: const Text('Dark mode'),
                          subtitle: Text(isDark ? 'Dark theme' : 'Light theme'),
                          value: isDark,
                          onChanged: (_) => ThemeController.instance.toggle(),
                        );
                      },
                    ),
                    if (user != null)
                      ListTile(
                        leading: const Icon(Icons.manage_accounts_outlined),
                        title: const Text('Edit profile & credentials'),
                        onTap: () {
                          Navigator.of(context).pop();
                          _openEditProfile();
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: ExtravagantBackground(
        subtle: true,
        child: IndexedStack(
          index: _index,
          children: [for (final t in widget.tabs) t.screen],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          for (final t in widget.tabs)
            NavigationDestination(icon: Icon(t.icon), label: t.label),
        ],
      ),
    );
  }
}

class _HeaderAvatar extends StatelessWidget {
  final String? photoBase64;
  final String initials;
  final double radius;

  const _HeaderAvatar({
    required this.photoBase64,
    required this.initials,
    this.radius = 18,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (photoBase64 != null && photoBase64!.isNotEmpty) {
      try {
        final bytes = base64Decode(photoBase64!);
        return CircleAvatar(
          radius: radius,
          backgroundImage: MemoryImage(bytes),
        );
      } catch (_) {}
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: theme.colorScheme.primaryContainer,
      child: Text(
        initials,
        style: TextStyle(
          fontSize: radius * 0.72,
          fontWeight: FontWeight.w700,
          color: theme.colorScheme.onPrimaryContainer,
        ),
      ),
    );
  }
}
