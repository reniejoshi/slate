import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/task.dart';
import '../../models/task_duration.dart';
import '../../models/theme.dart';
import '../../state/workspace.dart';
import 'markdown_shortcuts.dart';

class TaskInlineEditor extends StatefulWidget {
  final Task task;
  final WorkspaceController workspace;

  const TaskInlineEditor({
    super.key,
    required this.task,
    required this.workspace,
  });

  @override
  State<TaskInlineEditor> createState() => _TaskInlineEditorState();
}

class _TaskInlineEditorState extends State<TaskInlineEditor> {
  late final Task original = widget.task;
  late final title = TextEditingController(text: original.title);
  late final date = TextEditingController(text: _dateText(original.scheduled));
  late final deadline = TextEditingController(
    text: _dateText(original.deadline),
  );
  late final time = TextEditingController(
    text: original.scheduled == null || original.allDay
        ? ''
        : _timeText(original.scheduled!),
  );
  late final estimate = TextEditingController(
    text: original.minutes?.toString() ?? '',
  );
  final labelInput = TextEditingController();
  final titleFocus = FocusNode();
  final menus = <String, MenuController>{
    for (final field in [
      'P',
      'project',
      'D',
      'deadline',
      'T',
      'L',
      'milestone',
    ])
      field: MenuController(),
  };
  final visible = <String>{};
  final labelMenus = <String, MenuController>{};
  late String? priorityId = original.priorityId;
  late String? projectId = original.projectId;
  late String? milestoneId = original.milestoneId;
  late final labels = Set<String>.of(original.labels);
  String? error;
  bool saving = false;

  static String _dateText(DateTime? value) =>
      value == null ? '' : dateText(value.toLocal());

  static String _timeText(DateTime value) {
    final local = value.toLocal();
    return local.hour.toString().padLeft(2, '0') +
        ':' +
        local.minute.toString().padLeft(2, '0');
  }

  @override
  void initState() {
    super.initState();
    if (original.priorityId != null) visible.add('P');
    if (original.projectId != null) visible.add('project');
    if (original.scheduled != null) visible.add('D');
    if (original.deadline != null) visible.add('deadline');
    if (original.minutes != null) visible.add('T');
    if (original.labels.isNotEmpty) visible.add('L');
    if (original.milestoneId != null) visible.add('milestone');
    final requested = widget.workspace.editingField;
    final field = requested == 'assign' ? 'project' : requested;
    if (menus.containsKey(field)) visible.add(field!);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (field != null && menus.containsKey(field)) {
        menus[field]!.open();
      } else {
        titleFocus.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    for (final controller in [
      title,
      date,
      deadline,
      time,
      estimate,
      labelInput,
    ]) {
      controller.dispose();
    }
    titleFocus.dispose();
    super.dispose();
  }

  void openField(String field) {
    setState(() => visible.add(field));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) menus[field]!.open();
    });
  }

  TimeOfDay? parseTime(String value) {
    final match = RegExp(r'^([0-9]{1,2}):([0-9]{2})$').firstMatch(value.trim());
    if (match == null) return null;
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    return hour < 24 && minute < 60
        ? TimeOfDay(hour: hour, minute: minute)
        : null;
  }

  void addLabel() {
    final label = labelInput.text.trim().replaceFirst(RegExp(r'^@'), '');
    if (label.isEmpty) return;
    setState(() {
      labels.add(label);
      labelInput.clear();
    });
  }

  Future<void> save() async {
    if (saving) return;
    if (title.text.trim().isEmpty) {
      setState(() => error = 'Enter a task name');
      titleFocus.requestFocus();
      return;
    }
    final day = date.text.trim().isEmpty
        ? null
        : parseDate(date.text, DateTime.now());
    final due = deadline.text.trim().isEmpty
        ? null
        : parseDate(deadline.text, DateTime.now());
    final clock = parseTime(time.text);
    final minutes = parseTaskDuration(estimate.text);
    if (date.text.trim().isNotEmpty && day == null ||
        deadline.text.trim().isNotEmpty && due == null ||
        time.text.trim().isNotEmpty && (clock == null || day == null) ||
        estimate.text.trim().isNotEmpty && minutes == null) {
      setState(() => error = 'Check the date, time and estimate fields');
      return;
    }
    addLabel();
    final workspace = widget.workspace;
    final latest = workspace.tasks
        .where((t) => t.id == original.id)
        .firstOrNull;
    if (latest == null) return;
    final changes = <String, dynamic>{};
    if (title.text.trim() != original.title)
      changes['title'] = title.text.trim();
    if (priorityId != original.priorityId) changes['priorityId'] = priorityId;
    if (projectId != original.projectId) {
      changes['projectId'] = projectId;
      changes['section'] = null;
    }
    if (milestoneId != original.milestoneId)
      changes['milestoneId'] = milestoneId;
    if (minutes != original.minutes) changes['minutes'] = minutes;
    if (date.text.trim() != _dateText(original.scheduled) ||
        time.text.trim() !=
            (original.scheduled == null || original.allDay
                ? ''
                : _timeText(original.scheduled!))) {
      final scheduled = day == null
          ? null
          : DateTime(
              day.year,
              day.month,
              day.day,
              clock?.hour ?? 0,
              clock?.minute ?? 0,
            );
      changes['scheduled'] = scheduled?.toIso8601String();
      changes['allDay'] = clock == null;
    }
    if (deadline.text.trim() != _dateText(original.deadline)) {
      changes['deadline'] = due?.toIso8601String();
    }
    if (labels.length != original.labels.length ||
        !labels.containsAll(original.labels)) {
      changes['labels'] = labels.toList();
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await workspace.performUndoable(() async {
        final newLabels = labels
            .where((label) => !workspace.labels.contains(label))
            .toList();
        if (newLabels.isNotEmpty) {
          workspace.labels.addAll(newLabels);
          await workspace.saveSettings();
        }
        if (changes.isNotEmpty) await workspace.edit(latest, changes);
      });
      workspace.endTaskEdit(latest.id);
    } catch (exception, stack) {
      if (mounted) {
        setState(() {
          saving = false;
          error = 'Could not save task';
        });
      }
      FlutterError.reportError(
        FlutterErrorDetails(exception: exception, stack: stack),
      );
    }
  }

  Widget badge({
    required String field,
    required String label,
    required IconData icon,
    required Color color,
    required List<Widget> items,
    VoidCallback? remove,
  }) => _FieldBadge(
    controller: menus[field]!,
    label: label,
    icon: icon,
    color: color,
    items: items,
    remove: remove == null
        ? null
        : () {
            remove();
            setState(() => visible.remove(field));
          },
  );

  List<Widget> choices(
    Map<String, String> options,
    ValueChanged<String> select,
  ) => [
    for (final entry in options.entries)
      MenuItemButton(
        onPressed: () => setState(() => select(entry.key)),
        child: Text(entry.value),
      ),
  ];

  Widget inputPanel(String field, List<Widget> fields) => SizedBox(
    width: 220,
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ...fields,
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () {
                if (field == 'L') addLabel();
                setState(() {});
                menus[field]!.close();
              },
              child: const Text('Done'),
            ),
          ),
        ],
      ),
    ),
  );

  Widget input(
    TextEditingController controller,
    String hint, {
    VoidCallback? submit,
  }) => TextField(
    controller: controller,
    decoration: InputDecoration(hintText: hint, isDense: true),
    onSubmitted: (_) => submit?.call(),
  );

  @override
  Widget build(BuildContext context) {
    final w = widget.workspace;
    final c = context.slate;
    final priority = w.priority(priorityId);
    final project = w.projects.where((p) => p['id'] == projectId).firstOrNull;
    final milestone = w.milestones
        .where((m) => m['id'] == milestoneId)
        .firstOrNull;
    final fields = <String, String>{
      'P': 'Priority',
      'project': 'Project',
      'D': 'Date',
      'deadline': 'Deadline',
      'T': 'Estimate',
      'L': 'Labels',
      'milestone': 'Milestone',
    };
    return Focus(
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          if (menus.values.any((menu) => menu.isOpen))
            return KeyEventResult.ignored;
          w.endTaskEdit(original.id);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: c['surface'],
          border: Border.all(color: c['border']),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            MarkdownShortcuts(
              controller: title,
              child: TextField(
                controller: title,
                focusNode: titleFocus,
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Task name',
                  isDense: true,
                ),
                onSubmitted: (_) => save(),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      MenuAnchor(
                        menuChildren: [
                          for (final entry in fields.entries)
                            MenuItemButton(
                              onPressed: () => openField(entry.key),
                              child: Text(entry.value),
                            ),
                        ],
                        builder: (context, controller, _) => _SmallButton(
                          icon: Icons.add,
                          tooltip: 'Add field',
                          onPressed: () => controller.isOpen
                              ? controller.close()
                              : controller.open(),
                        ),
                      ),
                      if (visible.contains('P'))
                        badge(
                          field: 'P',
                          label: priority == null ? 'Priority' : priority.name,
                          icon: Icons.flag_outlined,
                          color: priority == null
                              ? c['muted']
                              : Color(priority.color),
                          items: choices({
                            '': 'No priority',
                            for (final p in w.priorities) p.id: p.name,
                          }, (id) => priorityId = id.isEmpty ? null : id),
                          remove: () => priorityId = null,
                        ),
                      if (visible.contains('project'))
                        badge(
                          field: 'project',
                          label: project?['name'] as String? ?? 'Project',
                          icon: Icons.folder_outlined,
                          color: c['accent'],
                          items: choices({
                            '': 'Inbox',
                            for (final p in w.projects)
                              p['id'] as String: p['name'] as String,
                          }, (id) => projectId = id.isEmpty ? null : id),
                          remove: () => projectId = null,
                        ),
                      if (visible.contains('D'))
                        badge(
                          field: 'D',
                          label: date.text.isEmpty
                              ? 'Date'
                              : date.text +
                                    (time.text.isEmpty ? '' : ' ' + time.text),
                          icon: Icons.event_outlined,
                          color: c['today'],
                          items: [
                            inputPanel('D', [
                              input(date, 'Date or today'),
                              input(time, 'Time (HH:mm), optional'),
                            ]),
                          ],
                          remove: () {
                            date.clear();
                            time.clear();
                          },
                        ),
                      if (visible.contains('deadline'))
                        badge(
                          field: 'deadline',
                          label: deadline.text.isEmpty
                              ? 'Deadline'
                              : 'Due ' + deadline.text,
                          icon: Icons.outlined_flag,
                          color: c['overdue'],
                          items: [
                            inputPanel('deadline', [
                              input(deadline, 'Deadline date'),
                            ]),
                          ],
                          remove: deadline.clear,
                        ),
                      if (visible.contains('T'))
                        badge(
                          field: 'T',
                          label: parseTaskDuration(estimate.text) == null
                              ? 'Estimate'
                              : '${parseTaskDuration(estimate.text)}m',
                          icon: Icons.timer_outlined,
                          color: c['muted'],
                          items: [
                            inputPanel('T', [
                              input(estimate, 'e.g. 25m or 1h'),
                            ]),
                          ],
                          remove: estimate.clear,
                        ),
                      if (visible.contains('L') && labels.isEmpty)
                        badge(
                          field: 'L',
                          label: 'Labels',
                          icon: Icons.label_outline,
                          color: c['accent'],
                          items: [
                            for (final label in {...w.labels, ...labels})
                              CheckboxMenuButton(
                                value: labels.contains(label),
                                closeOnActivate: false,
                                onChanged: (selected) => setState(() {
                                  selected == true
                                      ? labels.add(label)
                                      : labels.remove(label);
                                }),
                                child: Text('@' + label),
                              ),
                            inputPanel('L', [
                              input(labelInput, 'New label', submit: addLabel),
                            ]),
                          ],
                        ),
                      if (visible.contains('L'))
                        for (final label in labels)
                          _FieldBadge(
                            controller: label == labels.first
                                ? menus['L']!
                                : labelMenus.putIfAbsent(
                                    label,
                                    MenuController.new,
                                  ),
                            label: '@' + label,
                            icon: Icons.label_outline,
                            color: c['accent'],
                            items: [
                              for (final option in {...w.labels, ...labels})
                                CheckboxMenuButton(
                                  value: labels.contains(option),
                                  closeOnActivate: false,
                                  onChanged: (selected) => setState(() {
                                    selected == true
                                        ? labels.add(option)
                                        : labels.remove(option);
                                  }),
                                  child: Text('@' + option),
                                ),
                              inputPanel('L', [
                                input(
                                  labelInput,
                                  'New label',
                                  submit: addLabel,
                                ),
                              ]),
                            ],
                            remove: () => setState(() => labels.remove(label)),
                          ),
                      if (visible.contains('milestone'))
                        badge(
                          field: 'milestone',
                          label: milestone?['name'] as String? ?? 'Milestone',
                          icon: Icons.flag_circle_outlined,
                          color: c['muted'],
                          items: choices({
                            '': 'No milestone',
                            for (final m in w.milestones)
                              m['id'] as String: m['name'] as String,
                          }, (id) => milestoneId = id.isEmpty ? null : id),
                          remove: () => milestoneId = null,
                        ),
                    ],
                  ),
                ),
                _SmallButton(
                  icon: Icons.close,
                  tooltip: 'Cancel',
                  onPressed: () => w.endTaskEdit(original.id),
                ),
                _SmallButton(
                  icon: Icons.check,
                  tooltip: 'Save',
                  onPressed: saving ? null : save,
                ),
              ],
            ),
            if (error != null)
              Text(error!, style: TextStyle(color: c['overdue'], fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

class _FieldBadge extends StatelessWidget {
  final MenuController controller;
  final String label;
  final IconData icon;
  final Color color;
  final List<Widget> items;
  final VoidCallback? remove;

  const _FieldBadge({
    required this.controller,
    required this.label,
    required this.icon,
    required this.color,
    required this.items,
    this.remove,
  });

  @override
  Widget build(BuildContext context) => MenuAnchor(
    controller: controller,
    menuChildren: items,
    builder: (context, menu, _) => DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: context.slate['border']),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => menu.isOpen ? menu.close() : menu.open(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 15, color: color),
                  const SizedBox(width: 5),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: color, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (remove != null)
            InkWell(
              onTap: remove,
              child: Padding(
                padding: const EdgeInsets.only(right: 5, top: 5, bottom: 5),
                child: Icon(
                  Icons.close,
                  size: 14,
                  color: context.slate['muted'],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _SmallButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  const _SmallButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    label: tooltip,
    button: true,
    child: InkWell(
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(icon, size: 18, color: context.slate['accent']),
      ),
    ),
  );
}
