import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/validators.dart';
import '../../repositories/auth_repository.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/main_tabs_bar.dart';
import 'info_screen.dart';
import 'logout.dart';

class SettingsScreen extends StatefulWidget {
  final AuthRepository? authRepository;

  const SettingsScreen({super.key, this.authRepository});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final _repository = widget.authRepository ?? AuthRepository();
  bool _isPushOn = true;

  @override
  void initState() {
    super.initState();
    _repository.isPushNotificationsEnabled().then((isOn) {
      if (mounted) setState(() => _isPushOn = isOn);
    });
  }

  Future<void> _setPush(bool isOn) async {
    setState(() => _isPushOn = isOn);
    try {
      await _repository.setPushNotificationsEnabled(isOn);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isPushOn = !isOn);
      showMessage(context, 'Could not update notifications: $e');
    }
  }

  Future<void> _changePassword() async {
    final current = TextEditingController();
    final next = TextEditingController();
    final again = TextEditingController();

    final isDone = await showFormSheet(
      context,
      title: 'Change Password',
      fields: (_) => [
        PasswordField(
          label: 'Current password',
          controller: current,
          validator: (value) =>
              (value ?? '').isEmpty ? 'Enter your current password' : null,
        ),
        PasswordField(
          label: 'New password',
          controller: next,
          validator: (value) => value == current.text
              ? 'New password must be different'
              : Validators.password(value),
        ),
        PasswordField(
          label: 'Confirm new password',
          controller: again,
          validator: (value) =>
              value != next.text ? 'Passwords do not match' : null,
        ),
      ],
      action: 'Change Password',
      onSubmit: () => _repository.changePassword(
        currentPassword: current.text,
        newPassword: next.text,
      ),
    );
    if (isDone && mounted) showMessage(context, 'Password changed.');
  }

  void _openInfo(InfoPage page) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => InfoScreen(page)),
  );

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final arrow = Icon(Icons.chevron_right, size: 22, color: palette.sub);

    return AppPage(
      title: 'Account Settings',
      tabsBar: const MainTabsBar(selected: 3),
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SectionTitle('Preferences'),
          MenuRow(
            height: 54,
            icon: Icons.notifications_none,
            label: 'Notifications',
            trailing: AppSwitch(value: _isPushOn, onChanged: _setPush),
          ),
          ValueListenableBuilder(
            valueListenable: AppThemeState.instance.themeModeNotifier,
            builder: (_, mode, _) => MenuRow(
              height: 54,
              icon: Icons.dark_mode_outlined,
              label: 'Dark Mode',
              trailing: AppSwitch(
                value: mode == ThemeMode.dark,
                onChanged: (_) => AppThemeState.instance.toggleTheme(),
              ),
            ),
          ),
          const SizedBox(height: 22),
          const SectionTitle('Security'),
          MenuRow(
            height: 54,
            icon: Icons.lock_outline,
            label: 'Change Password',
            trailing: arrow,
            onTap: _changePassword,
          ),
          MenuRow(
            height: 54,
            icon: Icons.shield_outlined,
            label: 'Privacy and Security',
            trailing: arrow,
            onTap: () => _openInfo(InfoPage.privacy),
          ),
          const SizedBox(height: 22),
          const SectionTitle('Support'),
          MenuRow(
            height: 54,
            icon: Icons.help_outline,
            label: 'Help and Support',
            trailing: arrow,
            onTap: () => _openInfo(InfoPage.help),
          ),
          MenuRow(
            height: 54,
            icon: Icons.description_outlined,
            label: 'Terms and Conditions',
            trailing: arrow,
            onTap: () => _openInfo(InfoPage.terms),
          ),
          MenuRow(
            height: 54,
            icon: Icons.info_outline,
            label: 'About Leavexa',
            trailing: arrow,
            onTap: () => _openInfo(InfoPage.about),
          ),
          const SizedBox(height: 22),
          MenuRow(
            height: 54,
            icon: Icons.logout,
            label: 'Log Out',
            isDanger: true,
            onTap: () => logout(context, authRepository: _repository),
          ),
        ],
      ),
    );
  }
}
