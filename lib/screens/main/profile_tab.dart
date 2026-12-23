import 'package:flutter/material.dart';

import '../../core/routes/app_routes.dart';
import '../../core/theme/app_palette.dart';
import '../../models/user_model.dart';
import '../../widgets/app_avatar.dart';
import '../../widgets/app_widgets.dart';
import '../account/logout.dart';
import '../account/profile_photo.dart';
import 'home_tab.dart';

class ProfileTab extends StatelessWidget {
  final UserModel user;
  final OpenScreen onOpen;

  const ProfileTab({super.key, required this.user, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final arrow = Icon(Icons.chevron_right, size: 22, color: palette.sub);

    return LayoutBuilder(
      builder: (context, size) {
        final side = size.maxWidth > 760 ? (size.maxWidth - 720) / 2 : 20.0;
        return ListView(
          padding: EdgeInsets.fromLTRB(side, 24, side, 24),
          children: [
            Row(
              children: [
                if (user.isFaculty)
                  AppAvatar.user(user, size: 64)
                else
                  _photoButton(context),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.title,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: palette.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      if (user.isFaculty)
                        Text(
                          user.position,
                          style: TextStyle(fontSize: 14, color: palette.sub),
                        )
                      else
                        ..._ownName(palette),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            DetailRows(
              user.isFaculty ? _facultyRows : _staffRows,
              hints: user.isFaculty ? const {} : const {'Phone': '01XXXXXXXXX'},
            ),
            const SizedBox(height: 22),
            MenuRow(
              icon: Icons.edit_outlined,
              label: 'Edit Profile',
              trailing: arrow,
              onTap: () => onOpen(AppRoutes.editProfile),
            ),
            MenuRow(
              icon: Icons.settings_outlined,
              label: 'Account Settings',
              trailing: arrow,
              onTap: () => onOpen(AppRoutes.settings),
            ),
            MenuRow(
              icon: Icons.logout,
              label: 'Log Out',
              isDanger: true,
              onTap: () => logout(context),
            ),
          ],
        );
      },
    );
  }

  Map<String, String> get _facultyRows => {
    'Employee ID': user.employeeId,
    'Email': user.email,
    'Phone': user.phone ?? '',
    if (user.designation.isNotEmpty) 'Designation': user.designation,
    if (user.departmentName.isNotEmpty) 'Department': user.departmentName,
    if (user.office?.isNotEmpty ?? false) 'Office': user.office!,
  };

  Map<String, String> get _staffRows => {
    'Name': user.hasOwnName ? user.fullName : '',
    'Designation': user.hasOwnDesignation ? user.designation : '',
    'Phone': user.phone ?? '',
    'Email': user.email,
    'Employee ID': user.employeeId,
    if (user.departmentName.isNotEmpty) 'Department': user.departmentName,
    'Office': user.office ?? '',
  };

  List<Widget> _ownName(AppPalette palette) => [
    if (user.hasOwnName)
      Text(
        user.fullName,
        style: TextStyle(
          fontSize: 15,
          height: 1.4,
          fontWeight: FontWeight.w600,
          color: palette.text,
        ),
      ),
    if (user.hasOwnDesignation)
      Text(
        user.designation,
        style: TextStyle(fontSize: 14, height: 1.4, color: palette.sub),
      ),
    if (!user.hasOwnName || !user.hasOwnDesignation)
      InkWell(
        onTap: () => onOpen(AppRoutes.editProfile),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            user.hasOwnName
                ? 'Add your designation'
                : 'Add your name and designation',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: palette.primary,
            ),
          ),
        ),
      ),
  ];

  /// The photo with a small camera on it. A tap changes the photo.
  Widget _photoButton(BuildContext context) {
    final palette = AppPalette.of(context);
    return Semantics(
      button: true,
      label: 'Change profile picture',
      child: GestureDetector(
        onTap: () => changeProfilePhoto(context),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AppAvatar.user(user, size: 76),
            Positioned(
              right: -4,
              bottom: -2,
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: palette.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: palette.page, width: 2),
                ),
                child: Icon(
                  Icons.photo_camera_outlined,
                  size: 15,
                  color: palette.page,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
