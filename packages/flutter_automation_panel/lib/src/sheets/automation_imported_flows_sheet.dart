import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_automation_panel/src/blocks/automation_panel_button.dart';
import 'package:flutter_automation_panel/src/blocks/automation_panel_name_row.dart';
import 'package:flutter_automation_panel/src/blocks/automation_panel_sheet.dart';
import 'package:flutter_automation_panel/src/panel/automation_flow_import.dart';
import 'package:flutter_automation_panel/src/panel/automation_panel_controller.dart';
import 'package:flutter_automation_panel/src/sheets/automation_confirm_sheet.dart';
import 'package:flutter_automation_panel/src/theme/automation_panel_strings.dart';
import 'package:flutter_automation_panel/src/theme/automation_panel_theme.dart';

/// {@category Widgets}
///
/// The sheet of the imported flows.
///
/// The tester pastes a flow from the clipboard or chooses a file. The tester
/// also deletes a flow the tester no longer needs.
///
/// An import or a delete sets `isRestartRequired`. The panel adds the stored
/// flows to its catalogue when the app starts. The sheet marks a stored flow
/// that the panel drops. A flow of the build has the same name, or the file
/// does not read.
class AutomationImportedFlowsSheet extends StatefulWidget {
  /// The controller whose catalogue and state store the sheet reads.
  final AutomationPanelController controller;

  /// Called when the tester closes the sheet.
  final VoidCallback onClose;

  const AutomationImportedFlowsSheet({
    required this.controller,
    required this.onClose,
    super.key,
  });

  @override
  State<AutomationImportedFlowsSheet> createState() =>
      _AutomationImportedFlowsSheetState();
}

class _AutomationImportedFlowsSheetState
    extends State<AutomationImportedFlowsSheet> {
  List<String> _names = const [];
  Set<String> _skipped = const {};
  String? _rejection;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AutomationPanelStrings.of(context);
    final theme = AutomationPanelTheme.of(context);
    final hasFilePicker = widget.controller.definition.onPickFile != null;

    return AutomationPanelSheet(
      title: strings.importedFlows,
      onClose: widget.onClose,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AutomationPanelTheme.gapSmall,
        children: [
          AutomationPanelButton(
            label: strings.pasteFlow,
            kind: AutomationPanelButtonKind.primary,
            onPressed: _paste,
          ),
          if (hasFilePicker)
            AutomationPanelButton(
              label: strings.chooseFile,
              onPressed: _chooseFile,
            ),
          if (_rejection case final rejection?)
            Text(
              rejection,
              style: theme.textStyle(size: 13, color: theme.danger),
            ),
          if (_names.isEmpty)
            Text(strings.noImportedFlows, style: theme.textStyle(size: 13)),
          for (final name in _names)
            AutomationPanelNameRow(
              name: name,
              deleteTooltip: strings.deleteImportedFlow,
              note: _skipped.contains(name)
                  ? strings.importedFlowSkipped
                  : null,
              onDelete: () => _confirmDelete(name),
            ),
        ],
      ),
    );
  }

  Future<void> _reload() async {
    final store = widget.controller.mock.stateStore;

    if (store == null) {
      return;
    }

    final names = await store.listImportedFlows();
    final skipped = await AutomationFlowImport.listSkipped(
      widget.controller.definition.catalogue,
      store: store,
    );

    if (mounted) {
      setState(() {
        _names = names;
        _skipped = skipped.toSet();
      });
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);

    return _import(data?.text ?? '');
  }

  Future<void> _chooseFile() async {
    final text = await widget.controller.definition.onPickFile?.call(context);

    if (text != null) {
      return _import(text);
    }
  }

  Future<void> _import(String text) async {
    final store = widget.controller.mock.stateStore;

    if (store == null) {
      return;
    }

    final result = await AutomationFlowImport.importText(
      text,
      store: store,
      catalogue: widget.controller.definition.catalogue,
      sections: widget.controller.mock.sections,
    );

    if (!mounted) {
      return;
    }

    if (result.isSaved) {
      widget.controller.definition.isRestartRequired.value = true;
    }

    setState(() => _rejection = _describe(result));

    await _reload();
  }

  String? _describe(AutomationFlowImportResult result) {
    final strings = AutomationPanelStrings.of(context);

    return switch (result.failure) {
      null => null,
      AutomationFlowImportFailure.notJson => strings.importNotJson,
      AutomationFlowImportFailure.otherVersion => strings.importOtherVersion,
      AutomationFlowImportFailure.flowCount => strings.importFlowCount,
      AutomationFlowImportFailure.invalidName => strings.importInvalidName(
        result.subject,
      ),
      AutomationFlowImportFailure.nameTaken => strings.importNameTaken(
        result.subject,
      ),
      AutomationFlowImportFailure.brokenScenario =>
        strings.importBrokenScenario(result.subject),
    };
  }

  Future<void> _confirmDelete(String name) {
    final strings = AutomationPanelStrings.of(context);

    return showAutomationConfirmSheet(
      context: context,
      title: strings.deleteImportedFlowQuestion(name),
      message: strings.deleteImportedFlowMessage,
      confirmLabel: strings.delete,
      onConfirmPressed: () => _delete(name),
    );
  }

  Future<void> _delete(String name) async {
    if (_isWalkedFlow(name)) {
      await widget.controller.exitWalk();
    }

    await widget.controller.mock.stateStore?.deleteImportedFlow(name);

    widget.controller.definition.isRestartRequired.value = true;

    await _reload();
  }

  bool _isWalkedFlow(String name) {
    return widget.controller.walk?.flow == name && !_skipped.contains(name);
  }
}
