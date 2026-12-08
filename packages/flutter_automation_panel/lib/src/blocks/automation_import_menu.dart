import 'package:flutter/material.dart';
import 'package:flutter_automation_panel/src/theme/automation_panel_strings.dart';
import 'package:flutter_automation_panel/src/theme/automation_panel_theme.dart';

/// {@category Widgets}
///
/// The import icon of the header. A tap opens a menu with Paste text and,
/// with an [onChooseFile] callback, Choose file.
class AutomationImportMenu extends StatelessWidget {
  static const _menuWidth = 200.0;

  /// Icon of the import action, which the hint of an empty filter shows too.
  static const icon = Icons.file_download_outlined;

  /// Called when the tester picks Paste text.
  final VoidCallback onPaste;

  /// Called when the tester picks Choose file, missing when the project gives
  /// no file picker. The menu then has no Choose file item.
  final VoidCallback? onChooseFile;

  const AutomationImportMenu({
    required this.onPaste,
    required this.onChooseFile,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final strings = AutomationPanelStrings.of(context);
    final theme = AutomationPanelTheme.of(context);
    final onChooseFile = this.onChooseFile;

    return PopupMenuButton<VoidCallback>(
      tooltip: strings.importTooltip,
      icon: const Icon(icon),
      color: theme.surface,
      position: PopupMenuPosition.under,
      constraints: const BoxConstraints.tightFor(width: _menuWidth),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AutomationPanelTheme.buttonRadius),
      ),
      onSelected: (action) => action(),
      itemBuilder: (_) => <PopupMenuEntry<VoidCallback>>[
        _item(theme, Icons.content_paste, strings.pasteFlow, onPaste),
        if (onChooseFile != null)
          PopupMenuItem<VoidCallback>(
            enabled: false,
            height: 1,
            padding: EdgeInsets.zero,
            child: Divider(height: 1, color: theme.lineSoft),
          ),
        if (onChooseFile != null)
          _item(
            theme,
            Icons.insert_drive_file_outlined,
            strings.chooseFile,
            onChooseFile,
          ),
      ],
    );
  }

  PopupMenuItem<VoidCallback> _item(
    AutomationPanelTheme theme,
    IconData icon,
    String label,
    VoidCallback action,
  ) {
    return PopupMenuItem<VoidCallback>(
      value: action,
      child: Row(
        spacing: AutomationPanelTheme.gapMedium,
        children: [
          Icon(icon, size: 20, color: theme.textSecondary),
          Text(label, style: theme.textStyle(size: 15)),
        ],
      ),
    );
  }
}
