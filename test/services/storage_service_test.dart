import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:leavexa/services/storage_service.dart';

void main() {
  late Directory folder;
  setUp(() async => folder = await Directory.systemTemp.createTemp());
  tearDown(() => folder.delete(recursive: true));

  Future<File> file(String name, List<int> bytes) =>
      File('${folder.path}/$name').writeAsBytes(bytes);

  final pdf = utf8.encode('%PDF-1.7 test');
  final png = [0x89, 0x50, 0x4E, 0x47, 0x0D];

  test('a PDF is sent as base64 text', () async {
    final text = await StorageService.readDocument(await file('a.pdf', pdf));
    expect(base64Decode(text), pdf);
  });

  test('a photo must be a JPG or PNG', () async {
    expect(await StorageService.readPhoto(await file('a.png', png)), isNotEmpty);
    expect(
      StorageService.readPhoto(await file('a.jpg', pdf)),
      throwsA(isA<StorageValidationException>()),
    );
  });

  test('the content is checked, not the name', () async {
    expect(
      StorageService.readDocument(await file('a.pdf', utf8.encode('MZ exe'))),
      throwsA(isA<StorageValidationException>()),
    );
  });

  test('big files are refused', () async {
    final big = [...pdf, ...List.filled(10 * 1024 * 1024, 0)];
    expect(
      StorageService.readDocument(await file('big.pdf', big)),
      throwsA(isA<StorageValidationException>()),
    );
  });

  test('a downloaded file keeps a safe name', () async {
    final saved = await StorageService.saveForViewing(
      '../my file.pdf',
      utf8.encode('x'),
    );
    expect(StorageService.nameOf(saved), '.._my_file.pdf');
    await saved.parent.delete(recursive: true);
  });
}
