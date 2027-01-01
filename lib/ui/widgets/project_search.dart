import 'package:flutter/material.dart';

import '../../models/theme.dart';
import '../../state/workspace.dart';
import 'project_view_settings.dart';
import 'labeled_icon_button.dart';

class ProjectSearch extends StatefulWidget {
  final WorkspaceController workspace;
  const ProjectSearch({super.key, required this.workspace});

  @override
  State<ProjectSearch> createState() => _ProjectSearchState();
}

class _ProjectSearchState extends State<ProjectSearch> {
  late final controller = TextEditingController(
    text: widget.workspace.viewQuery,
  );
  final focus = FocusNode();
  bool focused = false;

  @override
  void initState() {
    super.initState();
    focus.addListener(handleFocus);
  }

  void handleFocus() {
    if (mounted && focused != focus.hasFocus) {
      setState(() => focused = focus.hasFocus);
    }
  }

  @override
  void didUpdateWidget(covariant ProjectSearch oldWidget) {
    super.didUpdateWidget(oldWidget);
    final query = widget.workspace.viewQuery;
    if (controller.text != query) {
      controller.value = TextEditingValue(
        text: query,
        selection: TextSelection.collapsed(offset: query.length),
      );
    }
  }

  @override
  void dispose() {
    focus.removeListener(handleFocus);
    controller.dispose();
    focus.dispose();
    super.dispose();
  }

  String get token =>
      RegExp(r'\S*$').firstMatch(controller.text)?.group(0) ?? '';

  List<String> get suggestions {
    if (!focused || token.isEmpty) return const [];
    final current = token.startsWith('-') ? token.substring(1) : token;
    final colon = current.indexOf(':');
    const fields = [
      'is',
      'priority',
      'label',
      'section',
      'date',
      'deadline',
      'estimate',
      'milestone',
      'has',
      'no',
    ];
    if (colon < 0) {
      return fields
          .where((field) => field.startsWith(current.toLowerCase()))
          .map((field) => field + ':')
          .toList();
    }
    final field = current.substring(0, colon).toLowerCase();
    final prefix = current
        .substring(colon + 1)
        .replaceAll('"', '')
        .toLowerCase();
    final workspace = widget.workspace;
    final values = <String>{
      if (field == 'is') ...['open', 'closed'],
      if (field == 'has' || field == 'no')
        ...fields.where((f) => !['is', 'has', 'no'].contains(f)),
      if (!['is', 'has', 'no'].contains(field))
        for (final task in workspace.tasks.where(
          (t) => 'project:${t.projectId}' == workspace.selected,
        ))
          ...?workspace.queryFields(task)[field],
    };
    return values
        .where((v) => v.isNotEmpty && v.toLowerCase().startsWith(prefix))
        .take(8)
        .map((v) => field + ':' + (v.contains(' ') ? '"$v"' : v))
        .toList();
  }

  void choose(String suggestion) {
    final negative = token.startsWith('-') ? '-' : '';
    final prefix = controller.text.substring(
      0,
      controller.text.length - token.length,
    );
    final value =
        prefix + negative + suggestion + (suggestion.endsWith(':') ? '' : ' ');
    controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    widget.workspace.setViewQuery(value);
    focus.requestFocus();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.slate;
    final options = suggestions;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focus,
                onTap: () => setState(() => focused = true),
                onChanged: (value) {
                  widget.workspace.setViewQuery(value);
                  setState(() => focused = true);
                },
                onSubmitted: (_) {
                  focus.unfocus();
                  setState(() => focused = false);
                },
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Filter by keyword or field',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  suffixIconConstraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${widget.workspace.visible.length}',
                        style: TextStyle(color: colors['muted'], fontSize: 11),
                      ),
                      if (controller.text.isNotEmpty)
                        LabeledIconButton(
                          label: 'Clear filter',
                          icon: const Icon(Icons.close, size: 16),
                          visualDensity: VisualDensity.compact,
                          onPressed: () {
                            controller.clear();
                            widget.workspace.setViewQuery('');
                            setState(() {});
                          },
                        ),
                    ],
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            ProjectViewSettings(workspace: widget.workspace),
          ],
        ),
        if (options.isNotEmpty)
          Material(
            color: colors['surface'],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final option in options)
                  InkWell(
                    onTap: () => choose(option),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Text(
                        option,
                        style: TextStyle(color: colors['text'], fontSize: 13),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
