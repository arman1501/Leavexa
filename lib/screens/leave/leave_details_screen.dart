import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';

import '../../core/theme/app_palette.dart';
import '../../core/utils/format.dart';
import '../../models/leave_application_model.dart';
import '../../models/user_model.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/leave_repository.dart';
import '../../widgets/app_avatar.dart';
import '../../widgets/app_widgets.dart';
import 'applicant_screen.dart';

/// One leave request, for all roles. The buttons depend on the role.
class LeaveDetailsScreen extends StatelessWidget {
  final String? leaveId;
  final LeaveRepository? leaveRepository;

  const LeaveDetailsScreen({super.key, this.leaveId, this.leaveRepository});

  @override
  Widget build(BuildContext context) {
    final repository = leaveRepository ?? LeaveRepository();
    final id = leaveId ?? ModalRoute.of(context)!.settings.arguments! as String;
    return Loader(
      load: () => repository.getLeave(id),
      frame: (child) => AppPage(title: 'Request Details', child: child),
      builder: (leave, reload) => _LeaveDetails(
        leave: leave,
        user: AuthRepository.activeUser!,
        repository: repository,
        reload: reload,
      ),
    );
  }
}

class _LeaveDetails extends StatefulWidget {
  final LeaveApplicationModel leave;
  final UserModel user;
  final LeaveRepository repository;
  final Future<void> Function() reload;

  const _LeaveDetails({
    required this.leave,
    required this.user,
    required this.repository,
    required this.reload,
  });

  @override
  State<_LeaveDetails> createState() => _LeaveDetailsState();
}

class _LeaveDetailsState extends State<_LeaveDetails> {
  final _comment = TextEditingController();
  bool _isBusy = false;

  LeaveApplicationModel get _leave => widget.leave;
  UserModel get _user => widget.user;

  bool get _canDecide =>
      (_user.isDeptHead && _leave.isPending) ||
      (_user.isRegistrar && _leave.isForwarded);

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _isBusy = true);
    try {
      await action();
      await widget.reload();
      if (mounted) showMessage(context, done);
    } catch (e) {
      if (mounted) showMessage(context, '$e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _approve() async {
    final isHead = _user.isDeptHead;
    final isSure = await confirm(
      context,
      title: isHead ? 'Approve this request?' : 'Approve and finalize?',
      message: isHead
          ? 'The request goes to the Registrar / Dean for the final decision.'
          : _leave.isEstimate
          ? '${_leave.applicantName} will be on ${_leave.leaveTypeName}. '
                'The days are deducted when the joining date is confirmed.'
          : '${_leave.applicantName} will be on ${_leave.leaveTypeName}, '
                '${_leave.range}. ${_leave.totalDays} '
                '${_leave.totalDays == 1 ? 'day' : 'days'} will be deducted '
                'from the leave balance.',
      action: 'Approve',
    );
    if (!isSure) return;
    final comment = _comment.text.trim();
    await _run(
      () => isHead
          ? widget.repository.forwardLeave(_leave.id, comment)
          : widget.repository.approveLeave(_leave.id, comment),
      isHead ? 'Request sent to the Registrar / Dean.' : 'Leave approved.',
    );
  }

  Future<void> _reject() async {
    final isDone = await showFormSheet(
      context,
      title: 'Reject Request',
      message: '${_leave.applicantName} will see your reason.',
      fields: (_) => [
        AppTextField(
          label: 'Reason',
          controller: _comment,
          hint: 'Write the reason',
          maxLines: 3,
          capitalization: TextCapitalization.sentences,
          validator: (value) => (value ?? '').trim().isEmpty
              ? 'Write a reason for the applicant'
              : null,
        ),
      ],
      action: 'Reject Request',
      isDanger: true,
      onSubmit: () =>
          widget.repository.rejectLeave(_leave.id, _comment.text.trim()),
    );
    if (isDone) await _run(() async {}, 'Request rejected.');
  }

  Future<void> _cancel() async {
    final reason = TextEditingController();
    final isDone = await showFormSheet(
      context,
      title: 'Cancel this request?',
      message: _leave.isApproved
          ? 'The leave days go back to your balance.'
          : 'The request will not be reviewed any more.',
      fields: (_) => [
        AppTextField(
          label: 'Reason (optional)',
          controller: reason,
          maxLines: 2,
          capitalization: TextCapitalization.sentences,
        ),
      ],
      action: 'Cancel Request',
      closeLabel: 'Go Back',
      isDanger: true,
      onSubmit: () =>
          widget.repository.cancelLeave(_leave.id, reason.text.trim()),
    );
    if (isDone) await _run(() async {}, 'Request cancelled.');
  }

  /// Faculty submits the date. The Department Head confirms or corrects it.
  Future<void> _openJoiningForm() async {
    final isHead = _user.isDeptHead;
    final firstDate = _leave.startDate.add(const Duration(days: 1));
    var date = _leave.joiningDate;

    final isDone = await showFormSheet(
      context,
      title: 'Joining Date',
      message:
          'The first day back at the university. This day is not counted '
          'as leave.',
      fields: (setState) => [
        DateField(
          label: 'Joining date',
          value: date,
          firstDate: DateTime(firstDate.year, firstDate.month, firstDate.day),
          lastDate: LeaveApplicationModel.today,
          onChanged: (value) => setState(() => date = value),
          validator: (value) => value == null ? 'Select a date' : null,
          helper: date == null
              ? null
              : 'Final leave: ${formatDays(_leave.daysUntil(date!))}, from '
                    '${formatDate(_leave.startDate)}',
        ),
      ],
      action: isHead ? 'Confirm Date' : 'Submit Date',
      onSubmit: () => isHead
          ? widget.repository.confirmJoiningDate(_leave.id, date!)
          : widget.repository.submitJoiningDate(_leave.id, date!),
    );
    if (isDone) {
      await _run(
        () async {},
        isHead
            ? 'Joining date confirmed.'
            : 'Joining date sent to your Department Head.',
      );
    }
  }

  Future<void> _openDocument() => _run(() async {
    final file = await widget.repository.downloadDocument(_leave);
    final result = await OpenFilex.open(file.path);
    if (result.type != ResultType.done) {
      throw 'No app on this phone can open the file.';
    }
  }, 'Document opened.');

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final isOwner = _user.isFaculty;

    return AppPage(
      title: _canDecide ? 'Review Request' : 'Request Details',
      buttons: [
        if (_canDecide) ...[
          AppButton(
            'Reject Request',
            look: ButtonLook.danger,
            onPressed: _isBusy ? null : _reject,
          ),
          AppButton(
            _user.isDeptHead ? 'Approve Request' : 'Approve & Finalize',
            isBusy: _isBusy,
            onPressed: _approve,
          ),
        ] else if (isOwner && _leave.canCancel)
          AppButton(
            'Cancel Request',
            look: ButtonLook.danger,
            onPressed: _isBusy ? null : _cancel,
          ),
      ],
      child: RefreshIndicator(
        onRefresh: widget.reload,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              crossAxisAlignment: isOwner
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.center,
              children: [
                if (!isOwner) ...[
                  AppAvatar(
                    name: _leave.applicantName,
                    photoUrl: _leave.applicantPhoto,
                    size: 56,
                  ),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isOwner ? _leave.leaveTypeName : _leave.applicantName,
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          color: palette.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isOwner
                            ? 'Applied on ${formatDate(_leave.appliedAt)}'
                            : [
                                if (_leave.applicantDesignation.isNotEmpty)
                                  _leave.applicantDesignation,
                                _leave.departmentCode,
                              ].join(', '),
                        style: TextStyle(fontSize: 14, color: palette.sub),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: StatusText(_leave.status),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (!isOwner)
              MenuRow(
                icon: Icons.person_outline,
                label: 'View Profile',
                trailing: Icon(Icons.chevron_right, color: palette.sub),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => ApplicantScreen(_leave),
                  ),
                ),
              ),
            DetailRows({
              if (!isOwner) 'Leave type': _leave.leaveTypeName,
              if (_leave.needsJoiningDate)
                ..._sickLeaveRows
              else ...{
                'Dates': _leave.range,
                'Requested days': _leave.isHalfDay
                    ? 'Half day'
                    : formatDays(_leave.requestedDays),
                if (_leave.isApproved)
                  'Approved days': formatDays(_leave.deductedDays),
              },
              if (_leave.isApproved && _leave.finalApprovedAt != null)
                'Approved on': formatDate(_leave.finalApprovedAt!),
              if (_leave.balance case final balance? when _canDecide)
                'Leave balance':
                    '${balance.remaining} of ${balance.total} days left',
              'Reason': _leave.reason,
              if (_leave.isCancelled && _leave.cancelledAt != null)
                'Cancelled on': formatDate(_leave.cancelledAt!),
              if (_leave.cancelReason?.isNotEmpty ?? false)
                'Cancel reason': _leave.cancelReason!,
            }),
            if (_joiningButton case final button?)
              Padding(padding: const EdgeInsets.only(top: 16), child: button),
            if (_leave.documentName != null)
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: DocumentRow(
                  name: _leave.documentName!,
                  size: _leave.documentSize ?? 0,
                  action: 'View',
                  onAction: _isBusy ? null : _openDocument,
                ),
              ),
            // A Department Head decides first, so there is no progress to show
            if (!(_canDecide && _user.isDeptHead)) ...[
              const SizedBox(height: 22),
              const SectionTitle('Approval Progress'),
              const SizedBox(height: 10),
              _Timeline(_steps),
            ],
            if (_canDecide) ...[
              const SizedBox(height: 16),
              AppTextField(
                label: 'Comment (optional)',
                controller: _comment,
                hint: 'Write a comment for the applicant',
                maxLines: 3,
                capitalization: TextCapitalization.sentences,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Map<String, String> get _sickLeaveRows {
    final returnDate = _leave.expectedReturnDate;
    final joiningDate = _leave.joiningDate;
    final finalDays = _leave.finalDays;
    return {
      'First day of illness': formatDate(_leave.startDate),
      if (returnDate != null) 'Expected return': formatDate(returnDate),
      'Joining date': joiningDate == null
          ? 'Not submitted yet'
          : _leave.isEstimate
          ? '${formatDate(joiningDate)}, not confirmed'
          : formatDate(joiningDate),
      'Final leave days': _leave.isEstimate || finalDays == null
          ? 'Counted from the joining date'
          : formatDays(finalDays),
      if (_leave.joiningConfirmedAt != null)
        'Joining confirmed by':
            '${_leave.joiningConfirmedBy}, '
            '${formatDate(_leave.joiningConfirmedAt!)}',
      if (_leave.isApproved && !_leave.isEstimate)
        'Deducted from balance': formatDays(_leave.deductedDays),
    };
  }

  Widget? get _joiningButton {
    if (_isBusy || _leave.isRejected || _leave.isCancelled) return null;
    final hasDate = _leave.joiningDate != null;
    if (_user.isFaculty && _leave.canSubmitJoining) {
      return AppButton(
        hasDate ? 'Change Joining Date' : 'Submit Joining Date',
        icon: Icons.event_available_outlined,
        look: hasDate ? ButtonLook.outlined : ButtonLook.filled,
        onPressed: _openJoiningForm,
      );
    }
    if (_user.isDeptHead && _leave.needsJoiningDate && hasDate) {
      return AppButton(
        _leave.isEstimate ? 'Confirm Joining Date' : 'Correct Joining Date',
        icon: Icons.event_available_outlined,
        look: ButtonLook.outlined,
        onPressed: _openJoiningForm,
      );
    }
    return null;
  }

  List<_Step> get _steps {
    final head = _leave.headActionAt;
    final registrar = _leave.registrarActionAt;
    final isRejectedByHead = _leave.isRejected && registrar == null;

    String result(DateTime time, String? name, String? comment) => [
      '${name ?? ''}, ${formatDateTime(time)}',
      if (comment?.isNotEmpty ?? false) '“$comment”',
    ].join('\n');

    return [
      _Step(
        'Application Submitted',
        formatDateTime(_leave.appliedAt),
        'approved',
      ),
      if (head != null)
        _Step(
          isRejectedByHead
              ? 'Rejected by Department Head'
              : 'Approved by Department Head',
          result(head, _leave.headName, _leave.headComment),
          isRejectedByHead ? 'rejected' : 'approved',
        )
      else
        _Step(
          'Department Head Review',
          _leave.isCancelled
              ? 'Not reviewed'
              : _user.isDeptHead
              ? 'Waiting for your decision'
              : 'Waiting for the Department Head',
          _leave.isCancelled ? null : 'pending',
        ),
      if (registrar != null)
        _Step(
          _leave.isRejected ? 'Rejected by Registrar' : 'Approved by Registrar',
          result(registrar, _leave.registrarName, _leave.registrarComment),
          _leave.isRejected ? 'rejected' : 'approved',
        )
      else if (!isRejectedByHead)
        _Step(
          'Registrar Final Decision',
          _leave.isForwarded
              ? (_user.isRegistrar
                    ? 'Waiting for your decision'
                    : 'Waiting for the Registrar / Dean')
              : _leave.isCancelled
              ? 'Not reviewed'
              : 'Starts after the Department Head review',
          _leave.isForwarded ? 'pending' : null,
        ),
    ];
  }
}

class _Step {
  final String title;
  final String text;
  final String? status; // null when the step has not started

  const _Step(this.title, this.text, this.status);
}

class _Timeline extends StatelessWidget {
  final List<_Step> steps;

  const _Timeline(this.steps);

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      children: [
        for (final (i, step) in steps.indexed)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      margin: const EdgeInsets.only(top: 4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: step.status == null
                            ? null
                            : palette.status(step.status!).$2,
                        border: step.status == null
                            ? Border.all(color: palette.line, width: 2)
                            : null,
                      ),
                    ),
                    if (i < steps.length - 1)
                      Expanded(
                        child: VerticalDivider(
                          width: 12,
                          thickness: 1,
                          color: palette.line,
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: i < steps.length - 1 ? 14 : 0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          step.title,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.4,
                            fontWeight: FontWeight.w600,
                            color: palette.text,
                          ),
                        ),
                        Text(
                          step.text,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: palette.sub,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
