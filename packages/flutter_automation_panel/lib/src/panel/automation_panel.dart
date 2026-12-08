import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_automation_mock/mock_catalogue.dart';
import 'package:flutter_automation_panel/src/blocks/automation_import_menu.dart';
import 'package:flutter_automation_panel/src/blocks/automation_panel_frame.dart';
import 'package:flutter_automation_panel/src/blocks/automation_panel_sheet.dart';
import 'package:flutter_automation_panel/src/blocks/automation_panel_status.dart';
import 'package:flutter_automation_panel/src/pages/automation_catalogue_text.dart';
import 'package:flutter_automation_panel/src/pages/automation_changes_page.dart';
import 'package:flutter_automation_panel/src/pages/automation_flow_map_page.dart';
import 'package:flutter_automation_panel/src/panel/automation_flow_import.dart';
import 'package:flutter_automation_panel/src/panel/automation_panel_changes.dart';
import 'package:flutter_automation_panel/src/panel/automation_panel_controller.dart';
import 'package:flutter_automation_panel/src/panel/automation_panel_scope.dart';
import 'package:flutter_automation_panel/src/sheets/automation_confirm_sheet.dart';
import 'package:flutter_automation_panel/src/sheets/automation_presets_sheet.dart';
import 'package:flutter_automation_panel/src/theme/automation_panel_strings.dart';
import 'package:flutter_automation_panel/src/theme/automation_panel_theme.dart';

/// {@category Widgets}
///
/// The root page of the panel: the frame with the status row, the tabs and the
/// page of the chosen tab.
///
/// The header holds the import icon when the mock has a state store. Its menu
/// pastes a text from the clipboard or reads a file with `onPickFile` of the
/// definition. A file with steps is an imported flow. A file with one variant
/// and no steps is an imported preset. An import never asks for a restart. A
/// snack tells the result. A green snack has Open, which leads to the flow map
/// or to the Presets sheet. A red snack gives the reason.
///
/// The panel needs a [Navigator] and an [AutomationPanelScope] above it.
/// `AutomationPanelLauncher` gives both.
class AutomationPanel extends StatefulWidget {
  /// Index of the tab the panel opens on.
  final int initialTab;

  const AutomationPanel({this.initialTab = 0, super.key});

  @override
  State<AutomationPanel> createState() => _AutomationPanelState();
}

class _AutomationPanelState extends State<AutomationPanel> {
  int _selectedTab = 0;

  @override
  void initState() {
    super.initState();

    _selectedTab = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    final controller = AutomationPanelScope.of(context);
    final pages = controller.definition.pages;
    final page = pages[_selectedTab];

    return AutomationPanelFrame(
      title: page.label,
      onClose: controller.closePanel,
      action: _describeImportAction(context, controller),
      status: _describeStatus(context, controller),
      tabs: [for (final page in pages) page.label],
      selectedTab: _selectedTab,
      onTabSelected: (index) => setState(() => _selectedTab = index),
      child: page.builder(context),
    );
  }

  Widget? _describeImportAction(
    BuildContext context,
    AutomationPanelController controller,
  ) {
    if (controller.mock.stateStore == null) {
      return null;
    }

    final hasFilePicker = controller.definition.onPickFile != null;

    return AutomationImportMenu(
      onPaste: () => _paste(context, controller),
      onChooseFile: hasFilePicker
          ? () => _chooseFile(context, controller)
          : null,
    );
  }

  AutomationPanelStatus _describeStatus(
    BuildContext context,
    AutomationPanelController controller,
  ) {
    final strings = AutomationPanelStrings.of(context);

    return AutomationPanelStatus(
      text: controller.outcomeTitle ?? _resolveStateTitle(strings, controller),
      changeCount: AutomationPanelChanges.read(controller).count,
      isChanged: controller.isChanged,
      onPressed: () => _openChanges(context),
      actions: [
        AutomationPanelStatusAction(
          label: strings.presets,
          onPressed: () => _openPresets(context, controller),
        ),
        if (controller.isChanged)
          AutomationPanelStatusAction(
            label: strings.reset,
            onPressed: () => showAutomationResetSheet(
              context: context,
              controller: controller,
            ),
          ),
      ],
    );
  }

  String _resolveStateTitle(
    AutomationPanelStrings strings,
    AutomationPanelController controller,
  ) {
    return controller.isChanged ? strings.customMock : strings.defaultMock;
  }

  Future<void> _paste(
    BuildContext context,
    AutomationPanelController controller,
  ) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);

    if (context.mounted) {
      await _import(context, controller, data?.text ?? '');
    }
  }

  Future<void> _chooseFile(
    BuildContext context,
    AutomationPanelController controller,
  ) async {
    final text = await controller.definition.onPickFile?.call(context);

    if (text != null && context.mounted) {
      await _import(context, controller, text);
    }
  }

  Future<void> _import(
    BuildContext context,
    AutomationPanelController controller,
    String text,
  ) async {
    final store = controller.mock.stateStore;

    if (store == null) {
      return;
    }

    final result = await AutomationFlowImport.importText(
      text,
      store: store,
      catalogue: controller.definition.catalogue,
      sections: controller.mock.sections,
      targetIds: controller.definition.targetIds,
    );

    final name = result.name;

    if (result.kind == AutomationFlowImportKind.preset && name != null) {
      await controller.deleteImportedFlow(name);
    }

    await controller.loadImported();

    if (context.mounted) {
      _showResult(context, controller, result);
    }
  }

  void _showResult(
    BuildContext context,
    AutomationPanelController controller,
    AutomationFlowImportResult result,
  ) {
    final strings = AutomationPanelStrings.of(context);
    final name = result.name;
    final kind = result.kind;

    if (name == null || kind == null) {
      return _showSnack(
        context,
        text: strings.importRejected(_describeFailure(strings, result)),
        isError: true,
      );
    }

    switch (kind) {
      case AutomationFlowImportKind.flow:
        final flow = _findImportedFlow(controller, name);

        _showSnack(
          context,
          text: strings.importedFlowAdded(
            AutomationCatalogueText.read(
              flow?.title,
              name,
              strings.languageCode,
            ),
          ),
          onOpen: flow == null ? null : () => _openFlow(context, flow),
        );
      case AutomationFlowImportKind.preset:
        _showSnack(
          context,
          text: strings.importedPresetAdded(name),
          onOpen: () => _openPresets(context, controller),
        );
    }
  }

  AutomationCatalogueFlow? _findImportedFlow(
    AutomationPanelController controller,
    String name,
  ) {
    return controller.availableImportedFlows.firstWhereOrNull(
      (flow) => flow.name == name,
    );
  }

  String _describeFailure(
    AutomationPanelStrings strings,
    AutomationFlowImportResult result,
  ) {
    return switch (result.failure) {
      null => '',
      AutomationFlowImportFailure.notJson => strings.importNotJson,
      AutomationFlowImportFailure.otherVersion => strings.importOtherVersion,
      AutomationFlowImportFailure.flowCount => strings.importFlowCount,
      AutomationFlowImportFailure.invalidName => strings.importInvalidName(
        result.subject,
      ),
      AutomationFlowImportFailure.nameTaken => strings.importNameTaken(
        result.subject,
      ),
      AutomationFlowImportFailure.presetNameTaken =>
        strings.importPresetNameTaken(result.subject),
      AutomationFlowImportFailure.mixedVariants => strings.importMixedVariants(
        result.subject,
      ),
      AutomationFlowImportFailure.brokenScenario =>
        strings.importBrokenScenario(result.subject),
      AutomationFlowImportFailure.missingInBuild =>
        strings.importMissingInBuild(result.subject),
    };
  }

  void _showSnack(
    BuildContext context, {
    required String text,
    bool isError = false,
    VoidCallback? onOpen,
  }) {
    final strings = AutomationPanelStrings.of(context);
    final theme = AutomationPanelTheme.of(context);
    final messenger = ScaffoldMessenger.of(context);

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          persist: false,
          backgroundColor: isError ? theme.danger : theme.success,
          margin: const EdgeInsets.all(AutomationPanelTheme.gapLarge),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              AutomationPanelTheme.buttonRadius,
            ),
          ),
          content: Row(
            spacing: AutomationPanelTheme.gapMedium,
            children: [
              Icon(
                isError ? Icons.error_outline : Icons.check_circle_outline,
                size: 20,
                color: theme.surface,
              ),
              Expanded(
                child: Text(
                  text,
                  style: theme.textStyle(size: 14, color: theme.surface),
                ),
              ),
            ],
          ),
          action: onOpen == null
              ? null
              : SnackBarAction(
                  label: strings.openImported,
                  textColor: theme.surface,
                  onPressed: () {
                    if (context.mounted) {
                      onOpen();
                    }
                  },
                ),
        ),
      );
  }

  Future<void> _openFlow(BuildContext context, AutomationCatalogueFlow flow) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AutomationFlowMapPage(flow: flow),
      ),
    );
  }

  Future<void> _openChanges(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AutomationChangesPage()),
    );
  }

  Future<void> _openPresets(
    BuildContext context,
    AutomationPanelController controller,
  ) {
    return showAutomationPanelSheet<void>(
      context: context,
      builder: (sheetContext) {
        return AutomationPresetsSheet(
          controller: controller,
          onClose: () => Navigator.of(sheetContext).pop(),
        );
      },
    );
  }
}
