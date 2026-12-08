import 'package:flutter/material.dart';
import 'package:flutter_automation_mock/mock_catalogue.dart';
import 'package:flutter_automation_panel/src/blocks/automation_flow_tile.dart';
import 'package:flutter_automation_panel/src/blocks/automation_import_filter.dart';
import 'package:flutter_automation_panel/src/blocks/automation_empty_imported.dart';
import 'package:flutter_automation_panel/src/blocks/automation_panel_label.dart';
import 'package:flutter_automation_panel/src/blocks/automation_panel_search_field.dart';
import 'package:flutter_automation_panel/src/blocks/automation_unavailable_flow_tile.dart';
import 'package:flutter_automation_panel/src/pages/automation_catalogue_text.dart';
import 'package:flutter_automation_panel/src/pages/automation_flow_map_page.dart';
import 'package:flutter_automation_panel/src/panel/automation_panel_scope.dart';
import 'package:flutter_automation_panel/src/panel/automation_stored_flow.dart';
import 'package:flutter_automation_panel/src/sheets/automation_confirm_sheet.dart';
import 'package:flutter_automation_panel/src/theme/automation_panel_theme.dart';
import 'package:flutter_automation_panel/src/theme/automation_panel_strings.dart';

/// {@category Widgets}
///
/// The Flows tab: the flows of the catalogue under their groups, and the groups
/// under their areas, with a search over flows, outcomes and requests. A tap
/// opens the map of the flow.
///
/// With a state store in the mock, the chips All and Imported stand under the
/// search. All adds the section Imported at the bottom of the list. Imported
/// shows that section alone. The section lists the flows the tester can start.
/// Then it lists a grey card for each other flow, with the reason and a delete
/// button. The Imported chip counts only the flows the tester can start.
class AutomationFlowsPage extends StatefulWidget {
  const AutomationFlowsPage({super.key});

  @override
  State<AutomationFlowsPage> createState() => _AutomationFlowsPageState();
}

class _AutomationFlowsPageState extends State<AutomationFlowsPage> {
  String _query = '';
  bool _isImportedOnly = false;

  @override
  Widget build(BuildContext context) {
    final strings = AutomationPanelStrings.of(context);
    final theme = AutomationPanelTheme.of(context);
    final controller = AutomationPanelScope.of(context);
    final catalogue = controller.definition.catalogue;
    final hasStore = controller.mock.stateStore != null;
    final isImportedOnly = hasStore && _isImportedOnly;
    final flows = isImportedOnly
        ? const <AutomationCatalogueFlow>[]
        : controller.buildFlows.where(_matchesQuery).toList();
    final available = controller.availableImportedFlows
        .where(_matchesQuery)
        .toList();
    final unavailable = controller.importedFlows
        .where((stored) => !stored.isAvailable && _matchesStored(stored))
        .toList();

    return ListView(
      padding: const EdgeInsets.all(AutomationPanelTheme.gapLarge),
      children: [
        AutomationPanelSearchField(
          hint: strings.flowSearchHint,
          onChanged: (value) => setState(() => _query = value),
        ),
        if (hasStore) ...[
          const SizedBox(height: AutomationPanelTheme.gapMedium),
          AutomationImportFilter(
            isImportedOnly: isImportedOnly,
            importedCount: controller.availableImportedFlows.length,
            onChanged: (value) => setState(() => _isImportedOnly = value),
          ),
        ],
        for (final section in _sectionsOf(strings, catalogue, flows)) ...[
          const SizedBox(height: AutomationPanelTheme.gapMedium),
          if (section.areaTitle case final areaTitle?)
            Padding(
              padding: const EdgeInsets.only(
                bottom: AutomationPanelTheme.gapSmall,
              ),
              child: Text(
                areaTitle,
                style: theme.textStyle(
                  size: 16,
                  weight: FontWeight.w700,
                  color: theme.text,
                ),
              ),
            ),
          for (final group in section.groups) ...[
            Padding(
              padding: const EdgeInsets.only(
                bottom: AutomationPanelTheme.gapSmall,
              ),
              child: AutomationPanelLabel(text: group.title),
            ),
            for (final flow in group.flows) _FlowTile(flow: flow),
          ],
        ],
        if (hasStore && controller.importedFlows.isEmpty && isImportedOnly)
          const AutomationEmptyImported(),
        if (hasStore && (available.isNotEmpty || unavailable.isNotEmpty))
          _ImportedSection(available: available, unavailable: unavailable),
      ],
    );
  }

  bool _matchesStored(AutomationStoredFlow stored) {
    final strings = AutomationPanelStrings.of(context);

    return matchesSearchQuery(_query, [
      stored.name,
      _readStoredTitle(strings, stored),
    ]);
  }

  bool _matchesQuery(AutomationCatalogueFlow flow) {
    final strings = AutomationPanelStrings.of(context);

    return matchesSearchQuery(_query, [
      AutomationCatalogueText.read(flow.title, flow.name, strings.languageCode),
      for (final variant in flow.variants)
        AutomationCatalogueText.read(
          variant.title,
          variant.name,
          strings.languageCode,
        ),
      for (final variant in flow.variants)
        for (final step in variant.steps)
          for (final request in step.requests) request.path,
    ]);
  }

  List<_Section> _sectionsOf(
    AutomationPanelStrings strings,
    AutomationCatalogue catalogue,
    List<AutomationCatalogueFlow> flows,
  ) {
    final areas = {for (final area in catalogue.areas) area.name: area};
    final sections = <String, _Section>{};

    for (final group in _groupsOf(strings, catalogue, flows)) {
      final area = areas[group.area];
      final key = area?.name ?? group.name;
      final areaTitle = area == null
          ? null
          : AutomationCatalogueText.read(
              area.title,
              area.name,
              strings.languageCode,
            );

      sections.putIfAbsent(key, () => _Section(areaTitle)).groups.add(group);
    }

    return sections.values.toList();
  }

  List<_Group> _groupsOf(
    AutomationPanelStrings strings,
    AutomationCatalogue catalogue,
    List<AutomationCatalogueFlow> flows,
  ) {
    final groups = <_Group>[];

    for (final group in catalogue.groups) {
      final inGroup = flows.where((flow) => flow.group == group.name).toList();

      if (inGroup.isNotEmpty) {
        groups.add(
          _Group(
            group.name,
            _resolveGroupTitle(strings, group),
            inGroup,
            area: group.area,
          ),
        );
      }
    }

    final known = catalogue.groups.map((group) => group.name).toSet();
    final others = flows.where((flow) => !known.contains(flow.group)).toList();

    if (others.isNotEmpty) {
      groups.add(_Group('', strings.flows, others));
    }

    return groups;
  }

  String _resolveGroupTitle(
    AutomationPanelStrings strings,
    AutomationCatalogueGroup group,
  ) {
    return AutomationCatalogueText.read(
      group.title,
      group.name,
      strings.languageCode,
    );
  }
}

class _Group {
  final String name;
  final String title;
  final List<AutomationCatalogueFlow> flows;
  final String? area;

  const _Group(this.name, this.title, this.flows, {this.area});
}

class _Section {
  final String? areaTitle;
  final List<_Group> groups = [];

  _Section(this.areaTitle);
}

class _ImportedSection extends StatelessWidget {
  final List<AutomationCatalogueFlow> available;
  final List<AutomationStoredFlow> unavailable;

  const _ImportedSection({required this.available, required this.unavailable});

  @override
  Widget build(BuildContext context) {
    final strings = AutomationPanelStrings.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AutomationPanelTheme.gapMedium),
        Padding(
          padding: const EdgeInsets.only(bottom: AutomationPanelTheme.gapSmall),
          child: AutomationPanelLabel(text: strings.importedFlowsGroup),
        ),
        for (final flow in available) _FlowTile(flow: flow),
        for (final stored in unavailable) _UnavailableFlowTile(stored: stored),
      ],
    );
  }
}

class _FlowTile extends StatelessWidget {
  final AutomationCatalogueFlow flow;

  const _FlowTile({required this.flow});

  @override
  Widget build(BuildContext context) {
    final strings = AutomationPanelStrings.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: AutomationPanelTheme.gapSmall),
      child: AutomationFlowTile(
        title: AutomationCatalogueText.read(
          flow.title,
          flow.name,
          strings.languageCode,
        ),
        subtitle: _describeFlow(strings, flow),
        onPressed: () => _openFlow(context, flow),
      ),
    );
  }
}

class _UnavailableFlowTile extends StatelessWidget {
  final AutomationStoredFlow stored;

  const _UnavailableFlowTile({required this.stored});

  @override
  Widget build(BuildContext context) {
    final strings = AutomationPanelStrings.of(context);
    final controller = AutomationPanelScope.of(context);
    final reason = stored.unavailableReason;

    return Padding(
      padding: const EdgeInsets.only(bottom: AutomationPanelTheme.gapSmall),
      child: AutomationUnavailableFlowTile(
        title: _readStoredTitle(strings, stored),
        reason: reason == null
            ? ''
            : strings.importedFlowUnavailable(stored.name, reason),
        recordedOn: strings.importedRecordedOnLine(stored.app),
        onDelete: () => showAutomationDeleteImportedFlowSheet(
          context: context,
          controller: controller,
          name: stored.name,
        ),
      ),
    );
  }
}

String _readStoredTitle(
  AutomationPanelStrings strings,
  AutomationStoredFlow stored,
) {
  return AutomationCatalogueText.read(
    stored.flow?.title,
    stored.name,
    strings.languageCode,
  );
}

String _describeFlow(
  AutomationPanelStrings strings,
  AutomationCatalogueFlow flow,
) {
  final steps = flow.variants
      .map((variant) => variant.steps.where((step) => !step.isService).length)
      .fold<int>(0, (most, count) => count > most ? count : most);
  final parts = [
    strings.variantCount(flow.variants.length),
    if (steps > 0) strings.stepCount(steps),
    if (flow.fork != null) strings.oneFork,
  ];

  return parts.join(' · ');
}

Future<void> _openFlow(BuildContext context, AutomationCatalogueFlow flow) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => AutomationFlowMapPage(flow: flow)),
  );
}
