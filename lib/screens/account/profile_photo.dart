import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../models/user_model.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/user_repository.dart';
import '../../services/storage_service.dart';
import '../../widgets/app_widgets.dart';

/// Asks where the new photo is, then saves it for the signed-in user.
/// [onBusy] tells the screen when the upload starts and ends.
Future<void> changeProfilePhoto(
  BuildContext context, {
  UserRepository? repository,
  StorageService? storage,
  ValueChanged<bool>? onBusy,
}) async {
  final source = await showModalBottomSheet<PhotoSource>(
    context: context,
    backgroundColor: AppPalette.of(context).page,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const _SourceSheet(),
  );
  if (source == null || !context.mounted) return;

  await _save(context, onBusy, () async {
    final photo = await (storage ?? StorageService()).pickPhoto(source);
    return photo == null
        ? null
        : (repository ?? UserRepository()).savePhoto(photo);
  });
}

Future<void> removeProfilePhoto(
  BuildContext context, {
  UserRepository? repository,
  ValueChanged<bool>? onBusy,
}) => _save(
  context,
  onBusy,
  () => (repository ?? UserRepository()).removePhoto(),
);

Future<void> _save(
  BuildContext context,
  ValueChanged<bool>? onBusy,
  Future<UserModel?> Function() change,
) async {
  onBusy?.call(true);
  try {
    final user = await change();
    if (user == null) return;
    AuthRepository.activeUser = user;
    if (context.mounted) showMessage(context, 'Profile picture saved.');
  } catch (e) {
    if (context.mounted) showMessage(context, '$e');
  } finally {
    if (context.mounted) onBusy?.call(false);
  }
}

class _SourceSheet extends StatelessWidget {
  const _SourceSheet();

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('Profile Picture'),
          const SizedBox(height: 8),
          MenuRow(
            icon: Icons.photo_library_outlined,
            label: 'Choose from Gallery',
            onTap: () => Navigator.pop(context, PhotoSource.gallery),
          ),
          MenuRow(
            icon: Icons.folder_open_outlined,
            label: 'Choose from Files or Google Drive',
            onTap: () => Navigator.pop(context, PhotoSource.files),
          ),
        ],
      ),
    ),
  );
}
