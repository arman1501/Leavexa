import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'api_client.dart';

class UniversityInfo {
  final String name;
  final String address;
  final String phone;
  final String email;
  final String website;

  const UniversityInfo({
    required this.name,
    required this.address,
    required this.phone,
    required this.email,
    required this.website,
  });

  factory UniversityInfo.fromMap(Map<String, dynamic> map) => UniversityInfo(
    name: map['name'] as String? ?? '',
    address: map['address'] as String? ?? '',
    phone: map['phone'] as String? ?? '',
    email: map['email'] as String? ?? '',
    website: map['website'] as String? ?? '',
  );
}

class DirectoryMember {
  final String name;
  final String designation;
  final String department;
  final String departmentId;
  final String? imageUrl;

  const DirectoryMember({
    required this.name,
    required this.designation,
    required this.department,
    required this.departmentId,
    this.imageUrl,
  });

  factory DirectoryMember.fromMap(Map<String, dynamic> map) => DirectoryMember(
    name: map['name'] as String,
    designation: map['designation'] as String? ?? 'Faculty Member',
    department: map['department'] as String? ?? '',
    departmentId: map['deptId'] as String? ?? '',
    imageUrl: map['imageUrl'] as String?,
  );
}

/// University contact details from MySQL and the official faculty directory
/// (lus.ac.bd) that comes with the app.
class UniversityInfoService {
  final ApiClient _api;

  UniversityInfoService({ApiClient? api}) : _api = api ?? ApiClient();

  Future<UniversityInfo> getInfo() async {
    final settings = await _api.get('/settings') as Map<String, dynamic>;
    return UniversityInfo.fromMap(settings['university'] ?? const {});
  }

  /// Admin only.
  Future<void> saveInfo(Map<String, String> info) =>
      _api.put('/settings/university', {'value': info});

  Future<List<DirectoryMember>> getDirectory() async {
    final text = await rootBundle.loadString(
      'assets/data/official_faculty.json',
    );
    return [
      for (final item in jsonDecode(text) as List)
        DirectoryMember.fromMap(item),
    ];
  }

  /// Finds a member with the same name in the same department.
  static bool isInDirectory(
    List<DirectoryMember> directory,
    String name,
    String departmentId,
  ) {
    String clean(String value) => value
        .toLowerCase()
        .replaceAll(RegExp(r'\b(dr|prof|engr|mr|ms|mrs|md)\b\.?'), '')
        .replaceAll(RegExp(r'[^a-z]'), '');
    return directory.any(
      (member) =>
          member.departmentId == departmentId &&
          clean(member.name) == clean(name),
    );
  }
}
