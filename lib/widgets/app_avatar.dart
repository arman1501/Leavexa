import 'package:flutter/material.dart';

import '../core/theme/app_palette.dart';
import '../core/utils/helpers.dart';
import '../models/user_model.dart';
import '../services/api_client.dart';

/// The profile photo. Without one: the short department name of a
/// Department Head (CSE), or the initials of anyone else.
class AppAvatar extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final String code;
  final double size;

  const AppAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    this.code = '',
    this.size = 44,
  });

  AppAvatar.user(UserModel user, {super.key, this.size = 44})
    : name = user.fullName,
      photoUrl = user.photoUrl,
      code = user.isDeptHead ? user.departmentCode : '';

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final initials = Center(
      child: Padding(
        padding: EdgeInsets.all(size * 0.12),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            code.isEmpty ? AppHelpers.initials(name) : code,
            style: TextStyle(
              color: palette.onMint,
              fontSize: size * 0.34,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );

    return ClipOval(
      child: Container(
        width: size,
        height: size,
        color: palette.mint,
        child: photoUrl == null || photoUrl!.isEmpty
            ? initials
            : Image.network(
                ApiClient.fileUrl(photoUrl!),
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => initials,
              ),
      ),
    );
  }
}
