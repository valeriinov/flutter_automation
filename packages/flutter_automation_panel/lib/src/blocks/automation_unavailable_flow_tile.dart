import 'package:flutter/material.dart';
import 'package:flutter_automation_panel/src/theme/automation_panel_strings.dart';
import 'package:flutter_automation_panel/src/theme/automation_panel_theme.dart';

/// {@category Widgets}
///
/// A grey card for an imported flow the tester cannot start. It shows the
/// title, the reason, the app of the file and a delete button.
class AutomationUnavailableFlowTile extends StatelessWidget {
  /// Title of the flow.
  final String title;

  /// Why the flow is unavailable.
  final String reason;

  /// The line that names the app of the file.
  final String recordedOn;

  /// Called when the tester presses the delete button.
  final VoidCallback onDelete;

  const AutomationUnavailableFlowTile({
    required this.title,
    required this.reason,
    required this.recordedOn,
    required this.onDelete,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final strings = AutomationPanelStrings.of(context);
    final theme = AutomationPanelTheme.of(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
      decoration: BoxDecoration(
        color: theme.surfaceQuiet,
        borderRadius: BorderRadius.circular(AutomationPanelTheme.cardRadius),
        border: Border.all(color: theme.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  title,
                  style: theme.textStyle(
                    size: 16,
                    weight: FontWeight.w600,
                    color: theme.textMuted,
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.block,
                        size: 14,
                        color: theme.textSecondary,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        reason,
                        style: theme.textStyle(
                          size: 13,
                          color: theme.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  recordedOn,
                  style: theme.textStyle(size: 13, color: theme.textMuted),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onDelete,
            tooltip: strings.deleteImportedFlow,
            icon: Icon(Icons.delete_outline, color: theme.danger),
          ),
        ],
      ),
    );
  }
}
