import 'package:flutter/material.dart';

import '../../core/routes/app_routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/utils/format.dart';
import '../../models/balance_change_model.dart';
import '../../models/leave_balance_model.dart';
import '../../repositories/leave_repository.dart';
import '../../widgets/app_widgets.dart';

/// Total, used, pending and remaining days, and every change of them.
class LeaveBalanceScreen extends StatelessWidget {
  final LeaveRepository? leaveRepository;

  const LeaveBalanceScreen({super.key, this.leaveRepository});

  Future<(List<LeaveBalanceModel>, List<BalanceChangeModel>)> _load() async {
    final repository = leaveRepository ?? LeaveRepository();
    return (
      await repository.getBalances(),
      await repository.getBalanceHistory(),
    );
  }

  @override
  Widget build(BuildContext context) => Loader(
    load: _load,
    frame: (child) => AppPage(title: 'Leave Balance', child: child),
    builder: (data, reload) {
      final (balances, history) = data;
      return AppPage(
        title: 'Leave Balance',
        child: RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              for (final balance in balances) _BalanceRow(balance),
              const SizedBox(height: 24),
              const SectionTitle('Balance History'),
              const SizedBox(height: 6),
              if (history.isEmpty)
                const StateMessage(
                  title: 'No changes yet',
                  message: 'Days taken from your balance will appear here.',
                ),
              for (final change in history)
                ListRow(
                  leading: _amount(context, change),
                  title: change.leaveTypeName,
                  subtitle: switch (change.action) {
                    'adjust' when change.requestId == null =>
                      'Yearly days changed, ${formatDate(change.createdAt)}',
                    'restore' =>
                      'Given back after cancellation, '
                          '${formatDate(change.createdAt)}',
                    'adjust' =>
                      'Joining date corrected, ${formatDate(change.createdAt)}',
                    _ => 'Leave taken, ${formatDate(change.createdAt)}',
                  },
                  trailing: Text(
                    '${change.newBalance} left',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppPalette.of(context).sub,
                    ),
                  ),
                  onTap: change.requestId == null
                      ? null
                      : () => Navigator.pushNamed(
                          context,
                          AppRoutes.leaveDetails,
                          arguments: change.requestId,
                        ),
                ),
            ],
          ),
        ),
      );
    },
  );

  Widget _amount(BuildContext context, BalanceChangeModel change) {
    final palette = AppPalette.of(context);
    final isTaken = change.deductedDays > 0;
    return SizedBox(
      width: 40,
      child: Text(
        isTaken ? '-${change.deductedDays}' : '+${change.restoredDays}',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: isTaken ? palette.danger : palette.approved.$2,
        ),
      ),
    );
  }
}

class _BalanceRow extends StatelessWidget {
  final LeaveBalanceModel balance;

  const _BalanceRow(this.balance);

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final numbers = {
      'Total': balance.total,
      'Used': balance.used,
      'Pending': balance.pending,
      'Remaining': balance.remaining,
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            balance.leaveTypeName,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: palette.text,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final MapEntry(:key, :value) in numbers.entries)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$value',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: key == 'Remaining'
                              ? palette.primary
                              : palette.text,
                        ),
                      ),
                      Text(
                        key,
                        style: TextStyle(fontSize: 13, color: palette.sub),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
