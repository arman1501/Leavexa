import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_palette.dart';
import '../../core/utils/format.dart';
import '../../models/leave_application_model.dart';
import '../../models/leave_balance_model.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/leave_repository.dart';
import '../../services/storage_service.dart';
import '../../widgets/app_widgets.dart';

class ApplyLeaveScreen extends StatelessWidget {
  final LeaveRepository? leaveRepository;

  const ApplyLeaveScreen({super.key, this.leaveRepository});

  @override
  Widget build(BuildContext context) {
    final repository = leaveRepository ?? LeaveRepository();
    return Loader(
      load: repository.getBalances,
      frame: (child) => AppPage(title: 'Apply for Leave', child: child),
      builder: (balances, _) =>
          _ApplyForm(repository: repository, balances: balances),
    );
  }
}

class _ApplyForm extends StatefulWidget {
  final LeaveRepository repository;
  final List<LeaveBalanceModel> balances;

  const _ApplyForm({required this.repository, required this.balances});

  @override
  State<_ApplyForm> createState() => _ApplyFormState();
}

class _ApplyFormState extends State<_ApplyForm> {
  final _form = GlobalKey<FormState>();
  final _reason = TextEditingController();
  final _storage = StorageService();

  String? _typeId;
  DateTime? _start;
  DateTime? _end;
  bool _isHalfDay = false;
  File? _document;
  int _documentSize = 0;
  bool _isBusy = false;

  String get _draftKey => 'leave_draft_${AuthRepository.activeUser?.uid}';

  /// For a sick leave [_end] is the expected return date, only an estimate.
  bool get _isSickLeave => _typeId == 'medical' && !_isHalfDay;

  int? get _days {
    final (start, end) = (_start, _end);
    if (start == null) return null;
    if (_isHalfDay) return 1;
    if (end == null || end.isBefore(start)) return null;
    final nights = DateTime.utc(
      end.year,
      end.month,
      end.day,
    ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
    return _isSickLeave ? nights : nights + 1;
  }

  @override
  void initState() {
    super.initState();
    _loadDraft();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _loadDraft() async {
    final text = (await SharedPreferences.getInstance()).getString(_draftKey);
    if (text == null || !mounted) return;
    final draft = jsonDecode(text) as Map<String, dynamic>;
    final typeId = draft['typeId'] as String?;
    setState(() {
      if (widget.balances.any((item) => item.leaveTypeId == typeId)) {
        _typeId = typeId;
      }
      _start = DateTime.tryParse(draft['start'] as String? ?? '');
      _end = DateTime.tryParse(draft['end'] as String? ?? '');
      _isHalfDay = draft['isHalfDay'] == true;
      _reason.text = draft['reason'] as String? ?? '';
    });
  }

  Future<void> _saveDraft() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _draftKey,
      jsonEncode({
        'typeId': _typeId,
        'start': _start?.toIso8601String(),
        'end': _end?.toIso8601String(),
        'isHalfDay': _isHalfDay,
        'reason': _reason.text,
      }),
    );
    if (mounted) showMessage(context, 'Draft saved on this phone.');
  }

  Future<void> _pickDocument() async {
    try {
      final file = await _storage.pickDocument();
      if (file == null) return;
      await StorageService.readDocument(file);
      final size = await file.length();
      if (mounted) {
        setState(() {
          _document = file;
          _documentSize = size;
        });
      }
    } catch (e) {
      if (mounted) showMessage(context, '$e');
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _isBusy = true);
    try {
      await widget.repository.applyLeave(
        leaveTypeId: _typeId!,
        startDate: _start!,
        endDate: _isHalfDay ? _start : (_isSickLeave ? null : _end),
        expectedReturnDate: _isSickLeave ? _end : null,
        isHalfDay: _isHalfDay,
        reason: _reason.text.trim(),
        document: _document,
      );
      await (await SharedPreferences.getInstance()).remove(_draftKey);
      if (!mounted) return;
      showMessage(context, 'Leave application submitted.');
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isBusy = false);
      showMessage(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final balance = widget.balances
        .where((item) => item.leaveTypeId == _typeId)
        .firstOrNull;
    final days = _days;
    final today = LeaveApplicationModel.today;
    final firstDate = DateTime(today.year - 1);
    final lastDate = DateTime(today.year + 1, 12, 31);

    final startField = DateField(
      label: _isSickLeave ? 'First day of illness' : 'Start date',
      value: _start,
      firstDate: firstDate,
      lastDate: lastDate,
      onChanged: (date) => setState(() => _start = date),
      validator: (date) => date == null ? 'Select a date' : null,
    );
    final endField = DateField(
      label: _isSickLeave ? 'Expected return' : 'End date',
      value: _end,
      firstDate: _start ?? firstDate,
      lastDate: lastDate,
      onChanged: (date) => setState(() => _end = date),
      validator: (date) {
        if (date == null) return 'Select a date';
        final start = _start;
        if (start == null) return null;
        if (_isSickLeave && !date.isAfter(start)) {
          return 'Must be after the first day';
        }
        return date.isBefore(start) ? 'Must not be before the start' : null;
      },
    );

    return AppPage(
      title: 'Apply for Leave',
      isFirstButtonSmall: true,
      buttons: [
        AppButton(
          'Save Draft',
          look: ButtonLook.outlined,
          onPressed: _isBusy ? null : _saveDraft,
        ),
        AppButton('Submit Application', isBusy: _isBusy, onPressed: _submit),
      ],
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            SelectField<String>(
              key: ValueKey(_typeId),
              label: 'Leave type',
              value: _typeId,
              options: {
                for (final item in widget.balances)
                  item.leaveTypeId: item.leaveTypeName,
              },
              helper: balance == null
                  ? null
                  : '${balance.remaining - balance.pending} of '
                        '${balance.total} days left',
              validator: (value) =>
                  value == null ? 'Select a leave type' : null,
              onChanged: (value) => setState(() => _typeId = value),
            ),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: startField),
                if (!_isHalfDay) ...[
                  const SizedBox(width: 12),
                  Expanded(child: endField),
                ],
              ],
            ),
            if (days != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _isSickLeave
                      ? 'About ${formatDays(days)}. The final days are counted '
                            'from your joining date when you are back.'
                      : formatDays(days, isHalfDay: _isHalfDay),
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: palette.sub,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Half Day Leave',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: palette.text,
                    ),
                  ),
                ),
                AppSwitch(
                  value: _isHalfDay,
                  onChanged: (value) => setState(() => _isHalfDay = value),
                ),
              ],
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Reason for leave',
              controller: _reason,
              hint: 'Write a short reason',
              maxLines: 3,
              capitalization: TextCapitalization.sentences,
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? 'Reason is required' : null,
            ),
            const SizedBox(height: 18),
            LabeledField(
              'Supporting document (optional)',
              helper: _document == null ? 'PDF, JPG or PNG, up to 10 MB' : null,
              child: _document == null
                  ? SizedBox(
                      width: double.infinity,
                      child: AppButton(
                        'Attach File',
                        icon: Icons.attach_file,
                        look: ButtonLook.outlined,
                        onPressed: _pickDocument,
                      ),
                    )
                  : DocumentRow(
                      name: StorageService.nameOf(_document!),
                      size: _documentSize,
                      action: 'Remove',
                      onAction: () => setState(() => _document = null),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
