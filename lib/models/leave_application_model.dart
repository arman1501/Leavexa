import 'leave_balance_model.dart';

class LeaveApplicationModel {
  final String id;
  final String applicantName;
  final String applicantEmployeeId;
  final String departmentId;
  final String departmentName;
  final String departmentCode; // CSE
  final String applicantDesignation;
  final String applicantEmail;
  final String? applicantPhone;
  final String? applicantOffice;
  final String? applicantPhoto;
  final String leaveTypeId;
  final String leaveTypeName;
  final DateTime startDate;
  final DateTime endDate;
  final int requestedDays;
  final int totalDays;
  final bool isHalfDay;
  final String reason;
  final String status; // pending, forwarded, approved, rejected, cancelled
  final DateTime appliedAt;

  // Sick leave: the return is an estimate until the joining date is confirmed
  final DateTime? expectedReturnDate;
  final DateTime? joiningDate;
  final DateTime? joiningConfirmedAt;
  final String? joiningConfirmedBy;
  final int? finalDays;
  final int deductedDays;

  final String? documentName;
  final int? documentSize;

  final String? headName;
  final String? headComment;
  final DateTime? headActionAt;

  final String? registrarName;
  final String? registrarComment;
  final DateTime? registrarActionAt;

  final String? cancelReason;
  final DateTime? cancelledAt;
  final DateTime? finalApprovedAt;

  /// The applicant's balance of this leave type. Only in the details.
  final LeaveBalanceModel? balance;

  const LeaveApplicationModel({
    required this.id,
    required this.applicantName,
    required this.applicantEmployeeId,
    required this.departmentId,
    required this.departmentName,
    this.departmentCode = '',
    this.applicantDesignation = '',
    this.applicantEmail = '',
    this.applicantPhone,
    this.applicantOffice,
    this.applicantPhoto,
    required this.leaveTypeId,
    required this.leaveTypeName,
    required this.startDate,
    required this.endDate,
    int? requestedDays,
    required this.totalDays,
    this.isHalfDay = false,
    required this.reason,
    this.status = 'pending',
    required this.appliedAt,
    this.expectedReturnDate,
    this.joiningDate,
    this.joiningConfirmedAt,
    this.joiningConfirmedBy,
    this.finalDays,
    this.deductedDays = 0,
    this.documentName,
    this.documentSize,
    this.headName,
    this.headComment,
    this.headActionAt,
    this.registrarName,
    this.registrarComment,
    this.registrarActionAt,
    this.cancelReason,
    this.cancelledAt,
    this.finalApprovedAt,
    this.balance,
  }) : requestedDays = requestedDays ?? totalDays;

  /// Leave dates are plain dates. Other times are shown in local time.
  static DateTime? _time(Object? value) =>
      value == null ? null : DateTime.parse(value as String).toLocal();

  static DateTime? _date(Object? value) =>
      value == null ? null : DateTime.parse(value as String);

  factory LeaveApplicationModel.fromMap(Map<String, dynamic> map) =>
      LeaveApplicationModel(
        id: '${map['id']}',
        applicantName: map['applicantName'] as String,
        applicantEmployeeId: map['applicantEmployeeId'] as String,
        departmentId: map['departmentId'] as String,
        departmentName: map['departmentName'] as String,
        departmentCode: map['departmentCode'] as String? ?? '',
        applicantDesignation: map['applicantDesignation'] as String? ?? '',
        applicantEmail: map['applicantEmail'] as String? ?? '',
        applicantPhone: map['applicantPhone'] as String?,
        applicantOffice: map['applicantOffice'] as String?,
        applicantPhoto: map['applicantPhoto'] as String?,
        leaveTypeId: map['leaveTypeId'] as String,
        leaveTypeName: map['leaveTypeName'] as String,
        startDate: DateTime.parse(map['startDate'] as String),
        endDate: DateTime.parse(map['endDate'] as String),
        requestedDays: map['requestedDays'] as int?,
        totalDays: map['totalDays'] as int,
        isHalfDay: map['isHalfDay'] == true,
        reason: map['reason'] as String,
        status: map['status'] as String,
        appliedAt: _time(map['appliedAt'])!,
        expectedReturnDate: _date(map['expectedReturnDate']),
        joiningDate: _date(map['joiningDate']),
        joiningConfirmedAt: _time(map['joiningConfirmedAt']),
        joiningConfirmedBy: map['joiningConfirmedBy'] as String?,
        finalDays: map['finalDays'] as int?,
        deductedDays: map['deductedDays'] as int? ?? 0,
        documentName: map['documentName'] as String?,
        documentSize: map['documentSize'] as int?,
        headName: map['headName'] as String?,
        headComment: map['headComment'] as String?,
        headActionAt: _time(map['headActionAt']),
        registrarName: map['registrarName'] as String?,
        registrarComment: map['registrarComment'] as String?,
        registrarActionAt: _time(map['registrarActionAt']),
        cancelReason: map['cancelReason'] as String?,
        cancelledAt: _time(map['cancelledAt']),
        finalApprovedAt: _time(map['finalApprovedAt']),
        balance: map['balance'] == null
            ? null
            : LeaveBalanceModel.fromMap(map['balance']),
      );

  bool get isPending => status == 'pending';
  bool get isForwarded => status == 'forwarded';
  bool get isApproved => status == 'approved';
  bool get isRejected => status == 'rejected';
  bool get isCancelled => status == 'cancelled';

  /// An approved leave can still be cancelled before its first day.
  bool get canCancel =>
      joiningConfirmedAt == null &&
      (isPending || isForwarded || (isApproved && startDate.isAfter(today)));

  static DateTime get today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  /// A sick leave has no fixed end until the person joins again.
  bool get needsJoiningDate => leaveTypeId == 'medical' && !isHalfDay;

  bool get isEstimate => needsJoiningDate && joiningConfirmedAt == null;

  /// The joining day is not a leave day. The backend counts the same way.
  int daysUntil(DateTime joiningDate) =>
      DateTime.utc(joiningDate.year, joiningDate.month, joiningDate.day)
          .difference(
            DateTime.utc(startDate.year, startDate.month, startDate.day),
          )
          .inDays;

  bool get _isOpen => !isRejected && !isCancelled;

  /// The faculty member can write the date from the second day of the illness.
  bool get canSubmitJoining =>
      isEstimate && _isOpen && startDate.isBefore(today);

  bool get isWaitingForJoiningCheck =>
      isEstimate && _isOpen && joiningDate != null;
}
