import 'package:flutter/material.dart';
import 'package:flutter_automation_panel/src/theme/automation_panel_strings.dart';
import 'package:flutter_automation_panel/src/theme/automation_panel_theme.dart';

/// {@category Widgets}
///
/// The two filter chips under the search of the Flows and Autorun tabs. They
/// are All and Imported. Imported shows the count of flows the tester can
/// start.
class AutomationImportFilter extends StatelessWidget {
  /// Whether the tester chose the Imported chip. Otherwise the tester chose
  /// All.
  final bool isImportedOnly;

  /// How many imported flows the tester can start.
  final int importedCount;

  /// Called with `true` when the tester taps Imported and with `false` when
  /// the tester taps All.
  final ValueChanged<bool> onChanged;

  const AutomationImportFilter({
    required this.isImportedOnly,
    required this.importedCount,
    required this.onChanged,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final strings = AutomationPanelStrings.of(context);

    return Row(
      spacing: AutomationPanelTheme.gapSmall,
      children: [
        _FilterChip(
          label: strings.allFilter,
          isSelected: !isImportedOnly,
          onPressed: () => onChanged(false),
        ),
        _FilterChip(
          label: strings.importedFilter(importedCount),
          isSelected: isImportedOnly,
          onPressed: () => onChanged(true),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  static const _height = 32.0;

  final String label;
  final bool isSelected;
  final VoidCallback onPressed;

  const _FilterChip({
    required this.label,
    required this.isSelected,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AutomationPanelTheme.of(context);

    return Material(
      color: isSelected ? theme.accentSoft : theme.surface,
      shape: StadiumBorder(
        side: BorderSide(color: isSelected ? theme.accent : theme.line),
      ),
      child: InkWell(
        onTap: onPressed,
        customBorder: const StadiumBorder(),
        child: Container(
          height: _height,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          child: Text(
            label,
            style: theme.textStyle(
              size: 13,
              weight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected ? theme.accent : theme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
