import 'ui/widgets/project_toolbar.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ui/widgets/project_actions.dart';
import 'ui/widgets/schedule_time.dart';

import 'data/database.dart';
import 'data/repository.dart';
import 'models/task.dart';
import 'models/theme.dart';
import 'state/workspace.dart';
import 'shortcuts/commands.dart';
import 'ui/widgets/sidebar.dart';

import 'ui/views/task_view.dart';
import 'ui/views/preferences.dart';
import 'ui/views/milestones.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final workspace = WorkspaceController(PlannerRepository(PlannerDatabase()));
  await workspace.load();
  runApp(SlateApp(workspace: workspace));
}

class SlateApp extends StatelessWidget {
  final WorkspaceController workspace;
  const SlateApp({super.key, required this.workspace});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: workspace,
    builder: (context, _) {
      final c = SlateColors(workspace.colors);
      final base = ThemeData.dark(useMaterial3: true);
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Slate',
        theme: base.copyWith(
          scaffoldBackgroundColor: c['canvas'],
          extensions: [c],
          colorScheme: base.colorScheme.copyWith(
            surface: c['surface'],
            primary: c['accent'],
            onSurface: c['text'],
          ),
          textTheme: base.textTheme.apply(
            fontFamily: 'JetBrains Mono',
            bodyColor: c['text'],
            displayColor: c['text'],
          ),
          dividerColor: c['border'],
          dialogTheme: DialogThemeData(backgroundColor: c['surface']),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              shape: const RoundedRectangleBorder(),
            ),
          ),
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(shape: const RoundedRectangleBorder()),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
              shape: const RoundedRectangleBorder(),
            ),
          ),
          chipTheme: base.chipTheme.copyWith(
            shape: const RoundedRectangleBorder(),
          ),
          inputDecorationTheme: InputDecorationTheme(
            border: OutlineInputBorder(borderRadius: BorderRadius.zero),
          ),
        ),
        home: PlannerShell(workspace: workspace),
      );
    },
  );
}

class PlannerShell extends StatefulWidget {
  final WorkspaceController workspace;
  const PlannerShell({super.key, required this.workspace});
  @override
  State<PlannerShell> createState() => _PlannerShellState();
}

class _PlannerShellState extends State<PlannerShell> {
  late final TaskTimer timer = TaskTimer(widget.workspace);
  WorkspaceController get w => widget.workspace;
  @override
  void dispose() {
    timer.dispose();
    focus.dispose();
    super.dispose();
  }

  KeyEventResult keyAction(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    if (!keyboard.isControlPressed) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.keyB) w.toggleSidebar();
    if (event.logicalKey == LogicalKeyboardKey.keyP) {
      palette(commands: keyboard.isShiftPressed);
    }
    if (event.logicalKey == LogicalKeyboardKey.digit1) w.navigate('Inbox');
    if (event.logicalKey == LogicalKeyboardKey.digit2) w.navigate('Today');
    if (event.logicalKey == LogicalKeyboardKey.digit3) w.navigate('Calendar');
    if (event.logicalKey == LogicalKeyboardKey.digit4) w.navigate('Milestones');
    final handled = {
      LogicalKeyboardKey.keyB,
      LogicalKeyboardKey.keyP,
      LogicalKeyboardKey.keyI,
      LogicalKeyboardKey.keyU,
      LogicalKeyboardKey.keyE,
      LogicalKeyboardKey.keyK,
      LogicalKeyboardKey.keyS,
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
    };
    return handled.contains(event.logicalKey)
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: focus,
      autofocus: true,
      onKeyEvent: keyAction,
      child: Scaffold(
        body: Column(
          children: [
            Expanded(
              child: Row(
                children: [
                  if (w.sidebar)
                    WorkspaceSidebar(
                      workspace: w,
                      addProject: addProject,
                      editProject: (project) =>
                          showProjectActions(context, w, project),
                    ),
                  Expanded(
                    child: Column(
                      children: [
                        _TopBar(
                          workspace: w,
                          onPalette: () => palette(commands: true),
                        ),
                        Expanded(
                          child: w.selected == 'Preferences'
                              ? PreferencesView(workspace: w)
                              : w.selected == 'Milestones'
                              ? MilestonesView(workspace: w)
                              : Column(
                                  children: [
                                    if (w.selected.startsWith('project:'))
                                      ProjectToolbar(
                                        key: ValueKey(w.selected),
                                        workspace: w,
                                      ),
                                    Expanded(
                                      child: TaskView(
                                        workspace: w,
                                        timer: timer,
                                        action: taskAction,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _StatusBar(workspace: w, timer: timer),
          ],
        ),
      ),
    );
  }

  final focus = FocusNode();
  Future<void> addProject() async {
    await showProjectActions(context, w);
  }

  Future<void> palette({required bool commands}) async {
    final items = commands
        ? [
            ...navigationCommands(w.navigate),
            PlannerCommand('Toggle sidebar', w.toggleSidebar),
            PlannerCommand('Shutdown Day', () {
              w.shutdownDay();
            }),
            PlannerCommand('Create project', addProject),
          ]
        : [
            for (final t in w.tasks.where((t) => !t.done))
              PlannerCommand(t.title, () {
                w.navigate(
                  t.projectId == null ? 'Inbox' : 'project:${t.projectId}',
                );
                taskAction(t, 'edit');
              }),
          ];
    await showDialog<void>(
      context: context,
      builder: (context) => _Palette(items: items),
    );
  }

  Future<void> taskAction(Task task, String action) async {
    if (action == 'menu' || action == 'edit') {
      final choice = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(task.title),
          children: [
            for (final entry in const [
              ('P', 'Priority'),
              ('L', 'Labels'),
              ('D', 'Date'),
              ('deadline', 'Deadline'),
              ('T', 'Estimate'),
              ('assign', 'Project / milestone'),
              ('delete', 'Delete'),
            ])
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, entry.$1),
                child: Text(entry.$2),
              ),
          ],
        ),
      );
      if (choice != null && mounted) await taskAction(task, choice);
      return;
    }
    if (action == 'P') {
      final id = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Priority'),
          children: [
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, 'none'),
              child: const Text('No Priority'),
            ),
            for (final p in w.priorities)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, p.id),
                child: Text(
                  '[!${p.name}]',
                  style: TextStyle(color: Color(p.color)),
                ),
              ),
          ],
        ),
      );
      if (id != null) {
        await w.edit(task, {'priorityId': id == 'none' ? null : id});
      }
    } else if (action == 'D' || action == 'deadline') {
      final date = await showDatePicker(
        context: context,
        initialDate:
            (action == 'D' ? task.scheduled : task.deadline) ?? DateTime.now(),
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
      );
      if (date != null) {
        var scheduled = date;
        var allDay = false;
        if (action == 'D' && mounted) {
          final result = await chooseScheduleTime(
            context,
            TimeOfDay.fromDateTime(task.scheduled ?? DateTime.now()),
          );
          if (result == null) return;
          final time = result.time;
          allDay = time == null;
          if (time != null) {
            scheduled = DateTime(
              date.year,
              date.month,
              date.day,
              time.hour,
              time.minute,
            );
          }
        }
        await w.edit(task, {
          action == 'D' ? 'scheduled' : 'deadline': scheduled.toIso8601String(),
          if (action == 'D') 'allDay': allDay,
        });
      }
    } else if (action == 'T') {
      final value = await askText(
        context,
        'Estimated minutes',
        initial: '${task.minutes}',
      );
      final minutes = int.tryParse(value ?? '');
      if (minutes != null && minutes > 0) {
        await w.edit(task, {'minutes': minutes});
      }
    } else if (action == 'L') {
      if (w.labels.isEmpty) {
        final label = await askText(context, 'Label name');
        if (label != null && label.isNotEmpty) {
          w.labels.add(label);
          await w.saveSettings();
        }
        return;
      }
      final labels = List<String>.of(task.labels);
      await showDialog<void>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setState) => AlertDialog(
            title: const Text('Labels'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final label in w.labels)
                  CheckboxListTile(
                    value: labels.contains(label),
                    title: Text('@$label'),
                    onChanged: (v) => setState(
                      () =>
                          v == true ? labels.add(label) : labels.remove(label),
                    ),
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      );
      await w.edit(task, {'labels': labels});
    } else if (action == 'editTitle' || action == 'section') {
      final value = await askText(
        context,
        action == 'section' ? 'Section name' : 'Task title',
        initial: action == 'section' ? task.section ?? '' : task.title,
      );
      if (value != null && value.isNotEmpty) {
        await w.edit(task, {action == 'section' ? 'section' : 'title': value});
      }
    } else if (action == 'assign') {
      final value = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Assign task'),
          children: [
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, 'inbox'),
              child: const Text('Inbox'),
            ),
            for (final p in w.projects)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, 'p:${p['id']}'),
                child: Text('# ${p['name']}'),
              ),
            for (final m in w.milestones)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, 'm:${m['id']}'),
                child: Text('◇ ${m['name']}'),
              ),
          ],
        ),
      );
      if (value != null) {
        await w.edit(task, {
          'projectId': value.startsWith('p:') ? value.substring(2) : null,
          'milestoneId': value.startsWith('m:') ? value.substring(2) : null,
        });
      }
    } else if (action == 'delete') {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Delete task?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (yes == true) await w.deleteTask(task);
    }
  }
}

class _TopBar extends StatelessWidget {
  final WorkspaceController workspace;
  final VoidCallback onPalette;
  const _TopBar({required this.workspace, required this.onPalette});
  @override
  Widget build(BuildContext context) {
    final c = context.slate;
    return Container(
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          if (!workspace.sidebar)
            IconButton(
              onPressed: workspace.toggleSidebar,
              icon: const Icon(Icons.menu, size: 18),
            ),
          const Spacer(),
          InkWell(
            onTap: onPalette,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(border: Border.all(color: c['border'])),
              child: Text(
                '⌕  Commands   Ctrl+Shift+P',
                style: TextStyle(color: c['muted'], fontSize: 11),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  final WorkspaceController workspace;
  final TaskTimer timer;
  const _StatusBar({required this.workspace, required this.timer});
  @override
  Widget build(BuildContext context) {
    final c = context.slate;
    return ListenableBuilder(
      listenable: timer,
      builder: (context, _) => Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        color: c['surface'],
        child: Row(
          children: [
            Text(
              'slate/workspace/${workspace.selected.split(':').first.toLowerCase()}',
              style: TextStyle(color: c['accent'], fontSize: 11),
            ),
            const SizedBox(width: 16),
            Text(
              '${workspace.visible.length} tasks',
              style: TextStyle(color: c['muted'], fontSize: 10),
            ),
            const SizedBox(width: 12),
            if (timer.task != null)
              InkWell(
                onTap: timer.stop,
                child: Text(
                  '■ ${timer.remaining}s',
                  style: TextStyle(color: c['accent'], fontSize: 11),
                ),
              ),
            if (timer.task == null)
              Text(
                '[TIMER: IDLE]',
                style: TextStyle(color: c['muted'], fontSize: 10),
              ),
            const Spacer(),
            Text(
              '[SYNC: ${workspace.syncState}]',
              style: TextStyle(color: c['accent'], fontSize: 10),
            ),
            const SizedBox(width: 16),
            Text(
              '[P]riority [L]abel [D]ate [T]ime',
              style: TextStyle(color: c['muted'], fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}

class _Palette extends StatefulWidget {
  final List<PlannerCommand> items;
  const _Palette({required this.items});
  @override
  State<_Palette> createState() => _PaletteState();
}

class _PaletteState extends State<_Palette> {
  String query = '';
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: TextField(
      autofocus: true,
      decoration: const InputDecoration(hintText: 'Search…'),
      onChanged: (v) => setState(() => query = v.toLowerCase()),
    ),
    content: SizedBox(
      width: 420,
      height: 300,
      child: ListView(
        children: [
          for (final item in widget.items.where(
            (i) => i.title.toLowerCase().contains(query),
          ))
            ListTile(
              title: Text(item.title),
              onTap: () {
                Navigator.pop(context);
                item.run();
              },
            ),
        ],
      ),
    ),
  );
}
