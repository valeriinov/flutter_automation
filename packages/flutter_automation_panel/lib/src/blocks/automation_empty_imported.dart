import 'package:flutter/material.dart';
import 'package:flutter_automation_panel/src/blocks/automation_import_menu.dart';
import 'package:flutter_automation_panel/src/theme/automation_panel_strings.dart';
import 'package:flutter_automation_panel/src/theme/automation_panel_theme.dart';

/// {@category Widgets}
///
/// The Imported filter of the Flows and Autorun tabs shows it when it lists
/// no flow. It holds an icon, a title and a hint. The hint names the import
/// icon of the header.
class AutomationEmptyImported extends StatelessWidget {
  const AutomationEmptyImported({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = AutomationPanelStrings.of(context);
    final theme = AutomationPanelTheme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 48,
        horizontal: AutomationPanelTheme.gapLarge,
      ),
      child: Column(
        spacing: AutomationPanelTheme.gapMedium,
        children: [
          Icon(AutomationImportMenu.icon, size: 40, color: theme.textMuted),
          Text(
            strings.noImportedFlows,
            style: theme.textStyle(size: 16, weight: FontWeight.w700),
          ),
          Text.rich(
            TextSpan(
              text: strings.noImportedFlowsHintBefore,
              children: [
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Icon(
                    AutomationImportMenu.icon,
                    size: 18,
                    color: theme.text,
                  ),
                ),
                TextSpan(text: strings.noImportedFlowsHintAfter),
              ],
            ),
            textAlign: TextAlign.center,
            style: theme.textStyle(size: 14, color: theme.textSecondary),
          ),
        ],
      ),
    );
  }
}
