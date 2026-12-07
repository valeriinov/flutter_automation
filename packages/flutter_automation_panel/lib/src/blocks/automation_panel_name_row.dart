import 'package:flutter/material.dart';
import 'package:flutter_automation_panel/src/theme/automation_panel_theme.dart';

/// {@category Widgets}
///
/// A bordered row that shows a name and a delete button, such as a saved preset
/// or an imported flow.
class AutomationPanelNameRow extends StatelessWidget {
  /// The name the row shows.
  final String name;

  /// Tooltip of the delete button.
  final String deleteTooltip;

  /// Called when the tester presses the delete button.
  final VoidCallback onDelete;

  /// Called when the tester presses the name, missing when the name is not
  /// pressable.
  final VoidCallback? onPressed;

  /// Line under the name, missing when the row needs none.
  final String? note;

  /// Quiet line under the name, missing when the row needs none.
  final String? detail;

  /// Warning line under the name, missing when the row needs none. It does
  /// not hide the row.
  final String? warning;

  const AutomationPanelNameRow({
    required this.name,
    required this.deleteTooltip,
    required this.onDelete,
    this.onPressed,
    this.note,
    this.detail,
    this.warning,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AutomationPanelTheme.of(context);
    final note = this.note;
    final detail = this.detail;
    final warning = this.warning;
    final isHidden = note != null;
    final label = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          Text(name, style: theme.textStyle(size: 15, weight: FontWeight.w600)),
          if (detail != null)
            Text(
              detail,
              style: theme.textStyle(size: 12, color: theme.textSecondary),
            ),
          if (warning != null)
            Text(
              warning,
              style: theme.textStyle(size: 12, color: theme.warningText),
            ),
          if (note != null)
            Text(note, style: theme.textStyle(size: 12, color: theme.danger)),
        ],
      ),
    );

    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.only(left: 16, right: 4),
      decoration: BoxDecoration(
        color: isHidden ? theme.dangerSoft : theme.surface,
        borderRadius: BorderRadius.circular(AutomationPanelTheme.buttonRadius),
        border: Border.all(color: isHidden ? theme.dangerLine : theme.line),
      ),
      child: Row(
        spacing: 8,
        children: [
          if (isHidden)
            Icon(Icons.visibility_off_outlined, size: 18, color: theme.danger),
          Expanded(
            child: onPressed == null
                ? label
                : InkWell(onTap: onPressed, child: label),
          ),
          IconButton(
            onPressed: onDelete,
            tooltip: deleteTooltip,
            icon: Icon(Icons.delete_outline, color: theme.danger),
          ),
        ],
      ),
    );
  }
}
