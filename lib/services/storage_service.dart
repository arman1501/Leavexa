import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

class StorageValidationException implements Exception {
  final String message;
  const StorageValidationException(this.message);

  @override
  String toString() => message;
}

enum PhotoSource { gallery, files }

/// Picks files on the phone and checks them before they go to the backend.
/// The Android file picker also shows Google Drive.
class StorageService {
  static const int maxDocumentSizeBytes = 10 * 1024 * 1024;
  static const int maxProfileImageSizeBytes = 5 * 1024 * 1024;

  Future<File?> pickPhoto(PhotoSource source) =>
      source == PhotoSource.gallery
      ? _pick(FileType.image)
      : _pick(FileType.custom, ['jpg', 'jpeg', 'png']);

  Future<File?> pickDocument() =>
      _pick(FileType.custom, ['pdf', 'jpg', 'jpeg', 'png']);

  Future<File?> _pick(FileType type, [List<String>? extensions]) async {
    final files = await FilePicker.pickFiles(
      type: type,
      allowedExtensions: extensions,
    );
    final path = files.isEmpty ? null : files.first.path;
    return path == null ? null : File(path);
  }

  static String nameOf(File file) => file.uri.pathSegments.last;

  static Future<String> readPhoto(File file) =>
      _read(file, maxProfileImageSizeBytes, allowPdf: false);

  static Future<String> readDocument(File file) =>
      _read(file, maxDocumentSizeBytes, allowPdf: true);

  /// Returns the file as base64 text, which can travel inside JSON.
  static Future<String> _read(
    File file,
    int maxBytes, {
    required bool allowPdf,
  }) async {
    if (await file.length() > maxBytes) {
      throw StorageValidationException(
        'The file is too large. The limit is ${maxBytes ~/ (1024 * 1024)} MB.',
      );
    }
    final bytes = await file.readAsBytes();
    final isImage = _startsWith(bytes, [0xFF, 0xD8, 0xFF]) ||
        _startsWith(bytes, [0x89, 0x50, 0x4E, 0x47]);
    final isPdf = _startsWith(bytes, [0x25, 0x50, 0x44, 0x46]);
    if (!isImage && !(allowPdf && isPdf)) {
      throw StorageValidationException(
        allowPdf
            ? 'Please choose a PDF, JPG or PNG file.'
            : 'Please choose a JPG or PNG photo.',
      );
    }
    return base64Encode(bytes);
  }

  static bool _startsWith(Uint8List bytes, List<int> start) {
    if (bytes.length < start.length) return false;
    for (var i = 0; i < start.length; i++) {
      if (bytes[i] != start[i]) return false;
    }
    return true;
  }

  /// Keeps a downloaded document in the app's temporary folder.
  static Future<File> saveForViewing(String name, Uint8List bytes) async {
    final folder = await Directory.systemTemp.createTemp('leavexa');
    final safeName = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return File('${folder.path}/$safeName').writeAsBytes(bytes);
  }
}
