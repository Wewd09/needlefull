import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:needlefull/main.dart';
import 'package:needlefull/models/app_user.dart';
import 'package:needlefull/screens/edit_profile_screen.dart';
import 'package:needlefull/services/theme_controller.dart';
import 'package:needlefull/widgets/app_shell.dart';

void main() {
  testWidgets(
    'AppShell shows 3-line menu, dark mode toggle, and upper-right profile picture',
    (WidgetTester tester) async {
      ThemeController.instance.setThemeMode(ThemeMode.light);

      const user = AppUser(
        uid: 'u1',
        email: 'olivia@example.com',
        role: 'customer',
        displayName: 'Olivia Bennett',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(
            user: user,
            title: 'Needlefull / Shop Customer',
            subtitle: 'Customer',
            tabs: const [
              NavTab(
                icon: Icons.dashboard_outlined,
                label: 'Dashboard',
                screen: Center(child: Text('Home body')),
              ),
              NavTab(
                icon: Icons.payments_outlined,
                label: 'Payments',
                screen: Center(child: Text('Payments body')),
              ),
            ],
          ),
        ),
      );

      // No logout icon or back button in the AppBar; 3-line menu + profile avatar instead.
      expect(find.byIcon(Icons.logout), findsNothing);
      expect(find.byKey(const ValueKey('app-menu-button')), findsOneWidget);
      expect(find.byKey(const ValueKey('app-profile-button')), findsOneWidget);

      // Open application menu drawer via 3-line icon.
      await tester.tap(find.byKey(const ValueKey('app-menu-button')));
      await tester.pumpAndSettle();

      expect(find.text('Dark mode'), findsOneWidget);
      expect(find.text('Edit profile & credentials'), findsOneWidget);

      // Toggle dark mode.
      await tester.tap(find.byKey(const ValueKey('dark-mode-switch')));
      await tester.pumpAndSettle();
      expect(ThemeController.instance.isDarkMode, isTrue);

      // Close drawer and tap upper-right profile picture to see Edit & Log out.
      Navigator.of(tester.element(find.byType(Drawer))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('app-profile-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('profile-menu-edit')), findsOneWidget);
      expect(find.byKey(const ValueKey('profile-menu-logout')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('profile-menu-edit')));
      await tester.pumpAndSettle();

      expect(find.byType(EditProfileScreen), findsOneWidget);
      expect(find.text('Edit profile & credentials'), findsOneWidget);
    },
  );

  testWidgets('EditProfileScreen validates and saves updated credentials', (
    WidgetTester tester,
  ) async {
    const user = AppUser(
      uid: 'u1',
      email: 'olivia@example.com',
      role: 'customer',
      displayName: 'Olivia Bennett',
      phone: '09170000000',
    );

    AppUser? savedUser;

    await tester.pumpWidget(
      MaterialApp(
        home: EditProfileScreen(
          user: user,
          onSave: ({
            required AppUser currentUser,
            required String displayName,
            required String email,
            required String phone,
            String? photoBase64,
            String currentPassword = '',
            String newPassword = '',
          }) async {
            savedUser = currentUser.copyWith(
              displayName: displayName,
              email: email,
              phone: phone,
              photoBase64: photoBase64,
            );
            return savedUser!;
          },
        ),
      ),
    );

    await tester.enterText(
      find.byKey(const ValueKey('profile-name-field')),
      'Olivia B. Cruz',
    );
    await tester.enterText(
      find.byKey(const ValueKey('profile-phone-field')),
      '09171234567',
    );
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    final saveBtn = find.byKey(const ValueKey('profile-save-button'));
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(savedUser?.displayName, 'Olivia B. Cruz');
    expect(savedUser?.phone, '09171234567');
  });

  testWidgets('NeedlefullApp reacts to ThemeController dark mode toggle', (
    WidgetTester tester,
  ) async {
    ThemeController.instance.setThemeMode(ThemeMode.light);
    await tester.pumpWidget(const NeedlefullApp());
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.light,
    );

    ThemeController.instance.toggle();
    await tester.pump();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
  });
}
