class UserModel {
  final String uid;
  final String fullName;
  final String email;
  final String employeeId;
  final String departmentId;
  final String departmentName;
  final String departmentCode; // CSE
  final String designation;
  final String role;
  final String? phone;
  final String? photoUrl;
  final String? office;
  final bool isActive;
  final String approvalStatus;
  final DateTime createdAt;

  const UserModel({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.employeeId,
    required this.departmentId,
    required this.departmentName,
    this.departmentCode = '',
    required this.designation,
    required this.role,
    this.phone,
    this.photoUrl,
    this.office,
    this.isActive = false,
    this.approvalStatus = 'pending',
    required this.createdAt,
  });

  factory UserModel.fromMap(Map<String, dynamic> map) => UserModel(
    uid: map['uid'] as String? ?? '',
    fullName: map['fullName'] as String? ?? '',
    email: map['email'] as String? ?? '',
    employeeId: map['employeeId'] as String? ?? '',
    departmentId: map['departmentId'] as String? ?? '',
    departmentName: map['departmentName'] as String? ?? '',
    departmentCode: map['departmentCode'] as String? ?? '',
    designation: map['designation'] as String? ?? '',
    role: map['role'] as String? ?? '',
    phone: map['phone'] as String?,
    photoUrl: map['photoUrl'] as String?,
    office: map['office'] as String?,
    isActive: map['isActive'] == true,
    approvalStatus: map['approvalStatus'] as String? ?? 'pending',
    createdAt:
        DateTime.tryParse(map['createdAt'] as String? ?? '')?.toLocal() ??
        DateTime.fromMillisecondsSinceEpoch(0),
  );

  // ── Role helpers ──────────────────────────────────────────────────────────
  bool get isFaculty => role == 'faculty';
  bool get isDeptHead => role == 'department_head';
  bool get isRegistrar => role == 'registrar';
  bool get isAdmin => role == 'admin';

  // ── Approval / status helpers ───────────────────────────────────────────
  bool get isApproved => approvalStatus == 'approved';
  bool get isPending => approvalStatus == 'pending';
  bool get isRejected => approvalStatus == 'rejected';

  /// True when the account is both active AND approved — the minimum
  /// requirement for any role to access their dashboard.
  bool get isActiveAndApproved => isActive && isApproved;

  String get roleName => switch (role) {
    'department_head' => 'Department Head',
    'registrar' => 'Registrar / Dean',
    'admin' => 'Super Admin',
    _ => 'Faculty',
  };

  /// Below the own name: a faculty member sees "Lecturer", not "Faculty".
  String get position =>
      isFaculty && designation.isNotEmpty ? designation : roleName;

  /// The first staff accounts are named after the office, not after a person.
  bool get hasOwnName =>
      isFaculty ||
      !fullName.startsWith('Department Head') &&
          !const [
            'Office of the Registrar',
            'System Administrator',
          ].contains(fullName);

  bool get hasOwnDesignation => !const [
    '',
    'Department Head',
    'Registrar',
    'System Administrator',
  ].contains(designation);

  /// The big title on Home and on the profile.
  String get title => switch (role) {
    'faculty' => fullName,
    'department_head' =>
      'Department Head of ${departmentCode.isEmpty ? departmentName : departmentCode}',
    _ => roleName,
  };

  /// Registrar and Admin belong to an office, not to a department.
  String get workplace => switch (role) {
    'registrar' => 'Office of the Registrar',
    'admin' => 'Office of the Administrator',
    _ => departmentName,
  };
}
