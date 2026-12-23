import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../core/theme/app_palette.dart';
import '../core/utils/format.dart';
import '../models/leave_application_model.dart';
import '../models/user_model.dart';
import 'app_avatar.dart';

/// The green bar with the name of the screen.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final Widget? leading;
  final List<Widget> actions;

  const AppTopBar(
    this.title, {
    super.key,
    this.leading,
    this.actions = const [],
  });

  @override
  Size get preferredSize => const Size.fromHeight(58);

  @override
  Widget build(BuildContext context) => AppBar(
    title: Text(title),
    leading: Padding(
      padding: const EdgeInsets.only(left: 8),
      child:
          leading ??
          IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.maybePop(context),
          ),
    ),
    leadingWidth: 52,
    actions: [...actions, const SizedBox(width: 8)],
    toolbarHeight: 52,
    // A little more green under the title
    bottom: const PreferredSize(
      preferredSize: Size.fromHeight(6),
      child: SizedBox(height: 6),
    ),
    titleSpacing: 4,
    centerTitle: false,
    backgroundColor: AppPalette.of(context).header,
    foregroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    systemOverlayStyle: SystemUiOverlayStyle.light,
    titleTextStyle: Theme.of(context).textTheme.titleLarge?.copyWith(
      fontSize: 18,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
      color: Colors.white,
    ),
  );
}

/// A screen that is opened from another one: top bar, content, bottom buttons.
class AppPage extends StatelessWidget {
  final String title;
  final Widget child;
  final List<Widget> actions;
  final List<Widget> buttons;

  /// True for a small Cancel button beside a wide main button.
  final bool isFirstButtonSmall;

  /// Keeps the four tabs of the role at the bottom.
  final Widget? tabsBar;

  const AppPage({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
    this.buttons = const [],
    this.isFirstButtonSmall = false,
    this.tabsBar,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppPalette.of(context).page,
    appBar: AppTopBar(title, actions: actions),
    body: SafeArea(top: false, child: _MaxWidth(child: child)),
    bottomNavigationBar: buttons.isEmpty
        ? tabsBar
        : SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                8,
                20,
                20 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: _MaxWidth(
                heightFactor: 1,
                child: Row(
                  children: [
                    for (final (i, button) in buttons.indexed) ...[
                      if (i > 0) const SizedBox(width: 12),
                      Expanded(
                        flex: isFirstButtonSmall ? (i == 0 ? 35 : 65) : 1,
                        child: button,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
  );
}

/// Keeps lines short on tablets.
class _MaxWidth extends StatelessWidget {
  final Widget child;
  final double? heightFactor;

  const _MaxWidth({required this.child, this.heightFactor});

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    heightFactor: heightFactor,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: child,
    ),
  );
}

enum ButtonLook { filled, outlined, danger, dangerFilled }

class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final ButtonLook look;
  final IconData? icon;
  final bool isBusy;

  const AppButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.look = ButtonLook.filled,
    this.icon,
    this.isBusy = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final (background, foreground) = switch (look) {
      ButtonLook.filled => (palette.primary, palette.onPrimary),
      ButtonLook.outlined => (palette.card, palette.primary),
      ButtonLook.danger => (palette.card, palette.danger),
      ButtonLook.dangerFilled => (const Color(0xFFB3261E), Colors.white),
    };
    final hasLine = look == ButtonLook.outlined || look == ButtonLook.danger;

    return TextButton(
      onPressed: isBusy ? null : onPressed,
      style: TextButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        disabledBackgroundColor: background.withValues(alpha: 0.6),
        disabledForegroundColor: foreground.withValues(alpha: 0.8),
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: hasLine ? BorderSide(color: palette.line) : BorderSide.none,
        ),
        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
      ),
      child: isBusy
          ? SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: foreground,
              ),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 20),
                  const SizedBox(width: 8),
                ],
                Flexible(child: Text(label, textAlign: TextAlign.center)),
              ],
            ),
    );
  }
}

/// A title with an optional link on the right.
class SectionTitle extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;

  const SectionTitle(this.title, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: palette.text,
            ),
          ),
        ),
        if (action != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: palette.primary,
              padding: const EdgeInsets.only(left: 12),
              minimumSize: const Size(44, 44),
            ),
            child: Text(
              action!,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }
}

class SearchBox extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;

  const SearchBox({super.key, required this.hint, required this.onChanged});

  @override
  Widget build(BuildContext context) => TextField(
    onChanged: onChanged,
    textInputAction: TextInputAction.search,
    style: TextStyle(fontSize: 15, color: AppPalette.of(context).text),
    decoration: fieldDecoration(
      context,
      hint: hint,
      prefixIcon: Icons.search,
    ).copyWith(contentPadding: const EdgeInsets.symmetric(vertical: 10.5)),
  );
}

InputDecoration fieldDecoration(
  BuildContext context, {
  String? hint,
  IconData? prefixIcon,
  Widget? suffixIcon,
}) {
  final palette = AppPalette.of(context);
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        gapPadding: 0,
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(
      fontSize: 15,
      color: palette.sub,
      fontWeight: FontWeight.w400,
    ),
    filled: true,
    fillColor: palette.field,
    prefixIcon: prefixIcon == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(left: 13, right: 6),
            child: Icon(prefixIcon, size: 22, color: palette.sub),
          ),
    prefixIconConstraints: const BoxConstraints(minHeight: 46),
    suffixIcon: suffixIcon,
    contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
    enabledBorder: border(palette.line),
    disabledBorder: border(palette.line),
    focusedBorder: border(palette.primary, 1.5),
    errorBorder: border(palette.danger),
    focusedErrorBorder: border(palette.danger, 1.5),
  );
}

/// The red text under a field.
Widget fieldError(BuildContext context, String text) {
  final color = AppPalette.of(context).danger;
  return Row(
    children: [
      Icon(Icons.error, size: 16, color: color),
      const SizedBox(width: 5),
      Expanded(
        child: Text(
          text,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: color,
          ),
        ),
      ),
    ],
  );
}

/// A label with the field under it.
class LabeledField extends StatelessWidget {
  final String label;
  final Widget child;
  final String? helper;

  const LabeledField(this.label, {super.key, required this.child, this.helper});

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: palette.text,
          ),
        ),
        const SizedBox(height: 6),
        child,
        if (helper != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              helper!,
              style: TextStyle(fontSize: 13, color: palette.sub),
            ),
          ),
      ],
    );
  }
}

class AppTextField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization capitalization;
  final int maxLines;

  const AppTextField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.validator,
    this.keyboardType,
    this.inputFormatters,
    this.capitalization = TextCapitalization.none,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) => LabeledField(
    label,
    child: TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: maxLines > 1 ? TextInputType.multiline : keyboardType,
      inputFormatters: inputFormatters,
      textCapitalization: capitalization,
      maxLines: maxLines,
      style: TextStyle(fontSize: 15, color: AppPalette.of(context).text),
      decoration: fieldDecoration(context, hint: hint),
      errorBuilder: fieldError,
    ),
  );
}

class PasswordField extends StatefulWidget {
  final String label;
  final TextEditingController controller;
  final String? Function(String?)? validator;

  const PasswordField({
    super.key,
    required this.label,
    required this.controller,
    this.validator,
  });

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _isHidden = true;

  @override
  Widget build(BuildContext context) => LabeledField(
    widget.label,
    child: TextFormField(
      controller: widget.controller,
      validator: widget.validator,
      obscureText: _isHidden,
      errorBuilder: fieldError,
      style: TextStyle(fontSize: 15, color: AppPalette.of(context).text),
      decoration: fieldDecoration(
        context,
        suffixIcon: IconButton(
          tooltip: _isHidden ? 'Show password' : 'Hide password',
          onPressed: () => setState(() => _isHidden = !_isHidden),
          icon: Icon(
            _isHidden
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            color: AppPalette.of(context).sub,
          ),
        ),
      ),
    ),
  );
}

class SelectField<T> extends StatelessWidget {
  final String label;
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T?> onChanged;
  final String? helper;
  final String? Function(T?)? validator;

  const SelectField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.helper,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return LabeledField(
      label,
      helper: helper,
      child: DropdownButtonFormField<T>(
        initialValue: value,
        isExpanded: true,
        validator: validator,
        errorBuilder: fieldError,
        onChanged: onChanged,
        dropdownColor: palette.card,
        borderRadius: BorderRadius.circular(12),
        icon: Icon(Icons.keyboard_arrow_down_rounded, color: palette.sub),
        style: Theme.of(
          context,
        ).textTheme.bodyLarge?.copyWith(fontSize: 15, color: palette.text),
        hint: Text(
          'Select one',
          style: TextStyle(fontSize: 15, color: palette.sub),
        ),
        decoration: fieldDecoration(context),
        items: [
          for (final MapEntry(:key, :value) in options.entries)
            DropdownMenuItem(
              value: key,
              child: Text(value, overflow: TextOverflow.ellipsis),
            ),
        ],
      ),
    );
  }
}

class DateField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final DateTime firstDate;
  final DateTime lastDate;
  final ValueChanged<DateTime> onChanged;
  final String? Function(DateTime?)? validator;
  final String? helper;

  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.firstDate,
    required this.lastDate,
    required this.onChanged,
    this.validator,
    this.helper,
  });

  Future<void> _pick(BuildContext context) async {
    // Opens on the chosen date or today, inside the allowed range
    var start = value ?? DateUtils.dateOnly(DateTime.now());
    if (start.isBefore(firstDate)) start = firstDate;
    if (start.isAfter(lastDate)) start = lastDate;
    final date = await showDatePicker(
      context: context,
      firstDate: firstDate,
      lastDate: lastDate,
      initialDate: start,
    );
    if (date != null) onChanged(date);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return LabeledField(
      label,
      helper: helper,
      child: FormField<DateTime>(
        validator: (_) => validator?.call(value),
        builder: (field) => InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _pick(context),
          child: InputDecorator(
            decoration:
                fieldDecoration(
                  context,
                  suffixIcon: Icon(
                    Icons.event_outlined,
                    size: 22,
                    color: palette.sub,
                  ),
                ).copyWith(
                  error: field.errorText == null
                      ? null
                      : fieldError(context, field.errorText!),
                ),
            child: Text(
              value == null ? 'Select' : formatDate(value!),
              style: TextStyle(
                fontSize: 15,
                color: value == null ? palette.sub : palette.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Text tabs with a line under the selected one.
class TextTabs extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  const TextTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.line)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final (i, label) in labels.indexed)
              Semantics(
                selected: i == selected,
                button: true,
                child: InkWell(
                  onTap: () => onSelected(i),
                  child: Container(
                    height: 44,
                    margin: const EdgeInsets.only(right: 22),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          width: 2,
                          color: i == selected
                              ? palette.primary
                              : Colors.transparent,
                        ),
                      ),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: i == selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: i == selected ? palette.primary : palette.sub,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A coloured dot with the name of the status.
class StatusText extends StatelessWidget {
  final String status;

  const StatusText(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final color = AppPalette.of(context).status(status).$2;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          capitalize(status),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}

/// A list row with a thin line under it.
class ListRow extends StatelessWidget {
  final Widget leading;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final double padding;

  const ListRow({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
    this.padding = 16,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: padding),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: palette.line)),
        ),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                      color: palette.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: palette.sub,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 10), trailing!],
          ],
        ),
      ),
    );
  }
}

class LeaveRow extends StatelessWidget {
  final LeaveApplicationModel leave;

  /// True for lists that show the leaves of other people.
  final bool showName;
  final bool showDepartment;
  final bool showStatus;
  final double padding;
  final VoidCallback onTap;

  const LeaveRow({
    super.key,
    required this.leave,
    required this.onTap,
    this.showName = false,
    this.showDepartment = false,
    this.showStatus = true,
    this.padding = 16,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return ListRow(
      onTap: onTap,
      padding: padding,
      leading: SizedBox(
        width: 42,
        child: Column(
          children: [
            Text(
              '${leave.startDate.day}',
              style: TextStyle(
                fontSize: 21,
                height: 1.1,
                fontWeight: FontWeight.w700,
                color: palette.primary,
              ),
            ),
            Text(
              DateFormat('MMM').format(leave.startDate),
              style: TextStyle(
                fontSize: 12,
                height: 1.3,
                fontWeight: FontWeight.w500,
                color: palette.sub,
              ),
            ),
          ],
        ),
      ),
      title: showName ? leave.applicantName : leave.leaveTypeName,
      subtitle: !showName
          ? leave.summary
          : showDepartment
          ? '${leave.leaveTypeName}, ${leave.departmentCode}'
          : leave.leaveTypeName,
      trailing: showStatus ? StatusText(leave.status) : SideText(leave.days),
    );
  }
}

/// The small grey text at the end of a row.
class SideText extends StatelessWidget {
  final String text;

  const SideText(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: AppPalette.of(context).sub,
    ),
  );
}

class UserRow extends StatelessWidget {
  final UserModel user;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback onTap;

  const UserRow({
    super.key,
    required this.user,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) => ListRow(
    onTap: onTap,
    leading: AppAvatar.user(user),
    title: user.fullName,
    subtitle: subtitle,
    trailing: trailing,
  );
}

/// Rows with a label on the left and the value on the right.
class DetailRows extends StatelessWidget {
  final Map<String, String> rows;

  /// Faded examples for the rows that have no value yet.
  final Map<String, String> hints;

  const DetailRows(this.rows, {super.key, this.hints = const {}});

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.line)),
      ),
      child: Column(
        children: [
          for (final MapEntry(:key, :value) in rows.entries)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: palette.line)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    key,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: palette.sub,
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Text(
                      value.isEmpty ? hints[key] ?? 'Not provided' : value,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        fontWeight: FontWeight.w500,
                        color: value.isEmpty && hints.containsKey(key)
                            ? palette.sub.withValues(alpha: 0.5)
                            : palette.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The name and size of a file, with one action.
class DocumentRow extends StatelessWidget {
  final String name;
  final int size;
  final String action;
  final VoidCallback? onAction;

  const DocumentRow({
    super.key,
    required this.name,
    required this.size,
    required this.action,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final type = name.split('.').last.toUpperCase();
    return Row(
      children: [
        Icon(Icons.description_outlined, color: palette.sub),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: palette.text,
                ),
              ),
              Text(
                '$type, ${formatSize(size)}',
                style: TextStyle(fontSize: 13, color: palette.sub),
              ),
            ],
          ),
        ),
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(foregroundColor: palette.primary),
          child: Text(
            action,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

/// An icon and a label that open something.
class MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool isDanger;
  final bool isSelected;
  final double padding;
  final double height;

  const MenuRow({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.trailing,
    this.isDanger = false,
    this.isSelected = false,
    this.padding = 0,
    this.height = 50,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final color = isDanger
        ? palette.danger
        : isSelected
        ? palette.primary
        : palette.text;
    return Material(
      color: isSelected ? palette.mint : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: padding),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 22,
                  color: isDanger || isSelected ? color : palette.sub,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: color,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The switch of the settings and the leave form.
class AppSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const AppSwitch({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 44,
    height: 34,
    child: FittedBox(
      child: Switch(
        value: value,
        onChanged: onChanged,
        padding: EdgeInsets.zero,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        // An empty icon keeps the round part big when it is off
        thumbIcon: const WidgetStatePropertyAll(Icon(null)),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        activeTrackColor: const Color(0xFF2D6A4F),
        inactiveTrackColor: const Color(0xFF94A3B8),
      ),
    ),
  );
}

/// Grey rows while a list is loading.
class LoadingRows extends StatelessWidget {
  const LoadingRows({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    Widget box(double width, double height, double radius) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: palette.track,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
    return Semantics(
      label: 'Loading',
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        children: [
          for (var i = 0; i < 6; i++)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 18),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: palette.line)),
              ),
              child: Row(
                children: [
                  box(36, 36, 8),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      box(165, 10, 5),
                      const SizedBox(height: 10),
                      box(105, 10, 5),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A message in the middle: nothing to show, or a problem.
class StateMessage extends StatelessWidget {
  final String title;
  final String message;
  final String? action;
  final VoidCallback? onAction;
  final ButtonLook look;

  const StateMessage({
    super.key,
    required this.title,
    required this.message,
    this.action,
    this.onAction,
    this.look = ButtonLook.filled,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 72, horizontal: 20),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: palette.text,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, height: 1.5, color: palette.sub),
          ),
          if (action != null) ...[
            const SizedBox(height: 20),
            SizedBox(
              width: 180,
              child: AppButton(action!, look: look, onPressed: onAction),
            ),
          ],
        ],
      ),
    );
  }
}

/// Loads something, and shows the wait and the error with a retry button.
class Loader<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(T data, Future<void> Function() reload) builder;

  /// Puts a page around the wait and the error.
  final Widget Function(Widget child) frame;

  const Loader({
    super.key,
    required this.load,
    required this.builder,
    required this.frame,
  });

  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  T? _data;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await widget.load();
      if (mounted) {
        setState(() {
          _data = data;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return widget.frame(
        Center(
          child: StateMessage(
            title: 'Could not load',
            message: '$_error',
            action: 'Try Again',
            onAction: () {
              setState(() {
                _data = null;
                _error = null;
              });
              _load();
            },
          ),
        ),
      );
    }
    final data = _data;
    if (data == null) {
      return widget.frame(const LoadingRows());
    }
    return widget.builder(data, _load);
  }
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool isDanger = false,
}) async {
  final palette = AppPalette.of(context);
  final answer = await showDialog<bool>(
    context: context,
    builder: (dialog) => Dialog(
      backgroundColor: palette.card,
      insetPadding: const EdgeInsets.all(24),
      constraints: const BoxConstraints(maxWidth: 340),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: palette.text,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: TextStyle(fontSize: 14, height: 1.5, color: palette.sub),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    'Cancel',
                    look: ButtonLook.outlined,
                    onPressed: () => Navigator.pop(dialog, false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: AppButton(
                    action,
                    look: isDanger
                        ? ButtonLook.dangerFilled
                        : ButtonLook.filled,
                    onPressed: () => Navigator.pop(dialog, true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  return answer ?? false;
}

/// A form that slides up from the bottom. [onSubmit] runs before it closes,
/// and an error keeps it open. Returns true when it was saved.
Future<bool> showFormSheet(
  BuildContext context, {
  required String title,
  String? message,
  required List<Widget> Function(StateSetter setState) fields,
  required String action,
  required Future<void> Function() onSubmit,
  String closeLabel = 'Cancel',
  bool isDanger = false,
}) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppPalette.of(context).page,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _FormSheet(
      title: title,
      message: message,
      fields: fields,
      action: action,
      onSubmit: onSubmit,
      closeLabel: closeLabel,
      isDanger: isDanger,
    ),
  );
  return saved ?? false;
}

class _FormSheet extends StatefulWidget {
  final String title;
  final String? message;
  final List<Widget> Function(StateSetter setState) fields;
  final String action;
  final Future<void> Function() onSubmit;
  final String closeLabel;
  final bool isDanger;

  const _FormSheet({
    required this.title,
    required this.message,
    required this.fields,
    required this.action,
    required this.onSubmit,
    required this.closeLabel,
    required this.isDanger,
  });

  @override
  State<_FormSheet> createState() => _FormSheetState();
}

class _FormSheetState extends State<_FormSheet> {
  final _form = GlobalKey<FormState>();
  bool _isBusy = false;
  String? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      await widget.onSubmit();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        24,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: palette.text,
              ),
            ),
            if (widget.message != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  widget.message!,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: palette.sub,
                  ),
                ),
              ),
            const SizedBox(height: 16),
            for (final field in widget.fields(setState)) ...[
              field,
              const SizedBox(height: 16),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  _error!,
                  style: TextStyle(fontSize: 14, color: palette.danger),
                ),
              ),
            Row(
              children: [
                Expanded(
                  flex: 35,
                  child: AppButton(
                    widget.closeLabel,
                    look: ButtonLook.outlined,
                    onPressed: _isBusy ? null : () => Navigator.pop(context),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 65,
                  child: AppButton(
                    widget.action,
                    look: widget.isDanger
                        ? ButtonLook.dangerFilled
                        : ButtonLook.filled,
                    isBusy: _isBusy,
                    onPressed: _submit,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

void showMessage(
  BuildContext context,
  String message, {
  String? action,
  VoidCallback? onAction,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: Colors.white, fontSize: 14),
        ),
        action: action == null
            ? null
            : SnackBarAction(
                label: action,
                textColor: const Color(0xFF95D5B2),
                onPressed: onAction!,
              ),
        persist: false,
        backgroundColor: const Color(0xFF0F172A),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
}

/// Puts a message in the middle of the page. It can still be pulled to reload.
class CenteredMessage extends StatelessWidget {
  final Widget message;

  const CenteredMessage(this.message, {super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, size) => SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: size.maxWidth,
          minHeight: size.maxHeight,
        ),
        child: Center(child: message),
      ),
    ),
  );
}
