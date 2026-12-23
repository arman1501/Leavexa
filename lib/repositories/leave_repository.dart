import 'dart:io';

import 'package:intl/intl.dart';

import '../models/balance_change_model.dart';
import '../models/leave_application_model.dart';
import '../models/leave_balance_model.dart';
import '../models/leave_type_model.dart';
import '../models/report_row_model.dart';
import '../services/api_client.dart';
import '../services/storage_service.dart';

/// Leave requests and balances. The backend decides what each user may see.
class LeaveRepository {
  final ApiClient _api;

  LeaveRepository({ApiClient? api}) : _api = api ?? ApiClient();

  static final _day = DateFormat('yyyy-MM-dd');

  Future<List<LeaveApplicationModel>> getLeaves() async {
    final list = await _api.get('/leaves') as List;
    return [for (final item in list) LeaveApplicationModel.fromMap(item)];
  }

  Future<LeaveApplicationModel> getLeave(String id) async =>
      LeaveApplicationModel.fromMap(await _api.get('/leaves/$id'));

  Future<List<LeaveBalanceModel>> getBalances() async {
    final list = await _api.get('/balances') as List;
    return [for (final item in list) LeaveBalanceModel.fromMap(item)];
  }

  Future<List<BalanceChangeModel>> getBalanceHistory() async {
    final list = await _api.get('/balances/history') as List;
    return [for (final item in list) BalanceChangeModel.fromMap(item)];
  }

  Future<List<LeaveTypeModel>> getLeaveTypes() async {
    final list = await _api.get('/leave-types') as List;
    return [for (final item in list) LeaveTypeModel.fromMap(item)];
  }

  /// Admin: the yearly days of every faculty member.
  Future<void> updateLeaveDays(String leaveTypeId, int days) =>
      _api.put('/leave-types/$leaveTypeId', {'defaultDays': days});

  /// Registrar and Admin: requests and days that start in this year.
  Future<List<ReportRowModel>> getReport(int year) async {
    final list = await _api.get('/reports/leaves?year=$year') as List;
    return [for (final item in list) ReportRowModel.fromMap(item)];
  }

  /// A sick leave has an [expectedReturnDate], other leaves have an [endDate].
  Future<void> applyLeave({
    required String leaveTypeId,
    required DateTime startDate,
    DateTime? endDate,
    DateTime? expectedReturnDate,
    required bool isHalfDay,
    required String reason,
    File? document,
  }) async {
    await _api.post('/leaves', {
      'leaveTypeId': leaveTypeId,
      'startDate': _day.format(startDate),
      if (endDate != null) 'endDate': _day.format(endDate),
      if (expectedReturnDate != null)
        'expectedReturnDate': _day.format(expectedReturnDate),
      'isHalfDay': isHalfDay,
      'reason': reason,
      if (document != null)
        'document': {
          'fileName': StorageService.nameOf(document),
          'file': await StorageService.readDocument(document),
        },
    });
  }

  Future<File> downloadDocument(LeaveApplicationModel leave) async {
    final bytes = await _api.download('/leaves/${leave.id}/document');
    return StorageService.saveForViewing(leave.documentName!, bytes);
  }

  Future<void> cancelLeave(String id, String reason) =>
      _api.patch('/leaves/$id/cancel', {'reason': reason});

  Future<void> submitJoiningDate(String id, DateTime date) =>
      _api.patch('/leaves/$id/joining', {'joiningDate': _day.format(date)});

  /// Department Head: this decides the final days of a sick leave.
  Future<void> confirmJoiningDate(String id, DateTime date) => _api.patch(
    '/leaves/$id/joining/confirm',
    {'joiningDate': _day.format(date)},
  );

  Future<void> forwardLeave(String id, String comment) =>
      _api.patch('/leaves/$id/forward', {'comment': comment});

  Future<void> approveLeave(String id, String comment) =>
      _api.patch('/leaves/$id/approve', {'comment': comment});

  Future<void> rejectLeave(String id, String comment) =>
      _api.patch('/leaves/$id/reject', {'comment': comment});
}
