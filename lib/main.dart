import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'data/database.dart';
import 'data/repository.dart';
import 'models/task.dart';
import 'models/theme.dart';
import 'shortcuts/commands.dart';
import 'state/workspace.dart';
import 'ui/views/log.dart';
import 'ui/views/milestones.dart';
import 'ui/views/preferences.dart';
import 'ui/views/task_view.dart';
import 'ui/widgets/duration_prompt.dart';
import 'ui/widgets/labeled_icon_button.dart';
import 'ui/widgets/project_actions.dart';
import 'ui/widgets/project_toolbar.dart';
import 'ui/widgets/sidebar.dart';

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
        builder: (context, child) => TooltipVisibility(
          visible: defaultTargetPlatform != TargetPlatform.windows,
          child: child!,
        ),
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

class _PlannerShellState extends State<PlannerShell>
    with SingleTickerProviderStateMixin {
  late final TaskTimer timer = TaskTimer(
    widget.workspace,
    requestEstimate: (task) => promptForDuration(context, task),
  );
  WorkspaceController get w => widget.workspace;
  final _scrollKeys = <LogicalKeyboardKey>{};
  late final Ticker _scrollTicker = createTicker(_scrollFrame);
  AppLifecycleListener? _lifecycle;
  Duration _lastScrollTick = Duration.zero;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(keyAction);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(keyAction);
    _lifecycle?.dispose();
    _scrollTicker.dispose();
    timer.dispose();
    scroll.dispose();
    super.dispose();
  }

  bool get _editingText {
    final focus = FocusManager.instance.primaryFocus?.context;
    return focus != null &&
        (focus.widget is EditableText ||
            focus.findAncestorWidgetOfExactType<EditableText>() != null);
  }

  void _stopKeyScroll() {
    _scrollKeys.clear();
    if (_scrollTicker.isActive) _scrollTicker.stop();
    _lastScrollTick = Duration.zero;
  }

  void _scrollBy(double distance) {
    if (!scroll.hasClients || !scroll.position.hasContentDimensions) return;
    final position = scroll.position;
    final next = (position.pixels + distance).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (next != position.pixels) scroll.jumpTo(next);
  }

  void _scrollFrame(Duration elapsed) {
    final keyboard = HardwareKeyboard.instance;
    if (_editingText ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed ||
        keyboard.isShiftPressed ||
        Navigator.of(context).canPop()) {
      _stopKeyScroll();
      return;
    }
    final seconds = ((elapsed - _lastScrollTick).inMicroseconds / 1000000)
        .clamp(0.0, 0.05);
    _lastScrollTick = elapsed;
    final direction =
        (_scrollKeys.contains(LogicalKeyboardKey.keyJ) ? 1 : 0) -
        (_scrollKeys.contains(LogicalKeyboardKey.keyK) ? 1 : 0);
    _scrollBy(direction * 600 * seconds);
  }

  bool? _handleScrollKey(KeyEvent event) {
    final key = event.logicalKey;
    if (key != LogicalKeyboardKey.keyJ && key != LogicalKeyboardKey.keyK) {
      return null;
    }
    if (event is KeyUpEvent) {
      final wasHeld = _scrollKeys.remove(key);
      if (_scrollKeys.isEmpty) _stopKeyScroll();
      return wasHeld;
    }
    if (event is KeyRepeatEvent) return _scrollKeys.contains(key);
    if (event is! KeyDownEvent) return null;
    final keyboard = HardwareKeyboard.instance;
    if (_editingText ||
        Navigator.of(context).canPop() ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed ||
        keyboard.isShiftPressed) {
      return null;
    }
    if (_scrollKeys.add(key)) {
      _lifecycle ??= AppLifecycleListener(onInactive: _stopKeyScroll);
      _scrollBy(key == LogicalKeyboardKey.keyJ ? 12 : -12);
      if (!_scrollTicker.isActive) {
        _lastScrollTick = Duration.zero;
        _scrollTicker.start();
      }
    }
    return true;
  }

  Future<void> undoLastAction() async {
    try {
      await w.undo();
    } catch (error, stack) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Undo failed: $error')));
      }
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
    }
  }

  bool keyAction(KeyEvent event) {
    if (!mounted) return false;
    final keys = HardwareKeyboard.instance;
    final projectNavigation =
        w.selected.startsWith('project:') &&
        !_editingText &&
        !Navigator.of(context).canPop() &&
        !keys.isControlPressed &&
        !keys.isMetaPressed &&
        !keys.isAltPressed &&
        !keys.isShiftPressed;
    if (projectNavigation &&
        (event is KeyDownEvent || event is KeyRepeatEvent) &&
        (event.logicalKey == LogicalKeyboardKey.keyJ ||
            event.logicalKey == LogicalKeyboardKey.keyK)) {
      w.moveProjectFocus(event.logicalKey == LogicalKeyboardKey.keyJ ? 1 : -1);
      return true;
    }
    final scrollHandled = _handleScrollKey(event);
    if (scrollHandled != null) return scrollHandled;
    if (event is! KeyDownEvent || !mounted) return false;
    final keyboard = HardwareKeyboard.instance;
    final key = event.logicalKey;
    final editing = _editingText;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      if (!editing &&
          key == LogicalKeyboardKey.keyX &&
          !keyboard.isControlPressed &&
          !keyboard.isAltPressed &&
          !keyboard.isMetaPressed) {
        navigator.maybePop();
        return true;
      }
      return false;
    }
    final control = keyboard.isControlPressed || keyboard.isMetaPressed;
    if (keyboard.isControlPressed && key == LogicalKeyboardKey.tab) {
      w.cycleView(backward: keyboard.isShiftPressed);
      return true;
    }
    if (keyboard.isAltPressed && key == LogicalKeyboardKey.arrowLeft) {
      w.navigateBack();
      return true;
    }
    if (keyboard.isAltPressed && key == LogicalKeyboardKey.arrowRight) {
      w.navigateForward();
      return true;
    }
    if (control && key == LogicalKeyboardKey.comma) {
      w.navigate('Preferences');
      return true;
    }
    if (control && key == LogicalKeyboardKey.keyP) {
      palette(commands: keyboard.isShiftPressed);
      return true;
    }
    if (key == LogicalKeyboardKey.escape && w.quickAdd != null) {
      w.closeQuickTask();
      return true;
    }
    if (editing) return false;
    if (projectNavigation &&
        (key == LogicalKeyboardKey.keyX || key == LogicalKeyboardKey.keyE)) {
      final task = w.keyboardTask ?? w.hoveredTask;
      if (task == null) return false;
      if (key == LogicalKeyboardKey.keyX) {
        w.edit(task, {'done': !task.done});
      } else {
        w.beginTaskEdit(task.id);
      }
      return true;
    }
    if (control && !keyboard.isShiftPressed && key == LogicalKeyboardKey.keyZ) {
      undoLastAction();
      return true;
    }
    final plainKey = !control && !keyboard.isAltPressed;
    if (plainKey && key == LogicalKeyboardKey.delete) {
      final task = w.hoveredTask;
      if (task != null) {
        if (keyboard.isShiftPressed) {
          w.deleteTask(task);
        } else {
          taskAction(task, 'delete');
        }
        return true;
      }
    }
    final taskList =
        w.selected != 'Calendar' &&
        w.selected != 'Preferences' &&
        w.selected != 'Milestones';
    if (plainKey && taskList && key == LogicalKeyboardKey.keyA) {
      w.openQuickTask(atTop: keyboard.isShiftPressed);
      return true;
    }
    if (plainKey &&
        !keyboard.isShiftPressed &&
        key == LogicalKeyboardKey.keyS &&
        w.selected.startsWith('project:')) {
      addSection();
      return true;
    }
    if (plainKey &&
        !keyboard.isShiftPressed &&
        key == LogicalKeyboardKey.space) {
      final task = w.keyboardTask ?? w.hoveredTask ?? timer.mostRecentTask;
      if (task != null && !task.done) {
        timer.toggle(task);
        return true;
      }
    }
    if (keyboard.isShiftPressed && key == LogicalKeyboardKey.keyT) {
      palette(commands: false);
      return true;
    }
    if (!control) return false;
    if (key == LogicalKeyboardKey.keyB) {
      w.toggleSidebar();
      return true;
    }
    if (event.logicalKey == LogicalKeyboardKey.digit1) w.navigate('Inbox');
    if (event.logicalKey == LogicalKeyboardKey.digit2) w.navigate('Today');
    if (event.logicalKey == LogicalKeyboardKey.digit3) w.navigate('Calendar');
    if (event.logicalKey == LogicalKeyboardKey.digit4) w.navigate('Milestones');
    return {
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
    }.contains(key);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
                      if (!w.sidebar)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: LabeledIconButton(
                            label: 'Show sidebar',
                            onPressed: w.toggleSidebar,
                            icon: const Icon(
                              Icons.view_sidebar_outlined,
                              size: 18,
                            ),
                          ),
                        ),
                      Expanded(
                        child: w.selected == 'Preferences'
                            ? PreferencesView(
                                workspace: w,
                                scrollController: scroll,
                              )
                            : w.selected == 'Milestones'
                            ? MilestonesView(
                                workspace: w,
                                timer: timer,
                                action: taskAction,
                                scrollController: scroll,
                              )
                            : w.selected == 'Log'
                            ? LogView(workspace: w, scrollController: scroll)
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
                                      scrollController: scroll,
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
    );
  }

  final scroll = ScrollController();
  Future<void> addSection() async {
    final project = w.selected.substring(8);
    final name = await askText(context, 'New section');
    if (name == null || name.isEmpty) return;
    final added = await w.addSection(project, name);
    if (!added && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('A section with that name already exists.'),
        ),
      );
    }
  }

  Future<void> addProject() async {
    await showProjectActions(context, w);
  }

  Future<void> palette({required bool commands}) async {
    final items = commands
        ? [
            ...navigationCommands(w.navigate),
            for (final project in w.projects)
              PlannerCommand(
                project['name'] as String,
                () => w.navigate('project:${project['id']}'),
                section: 'Projects',
                icon: Icons.folder_outlined,
                hint: 'Jump to',
              ),
            for (final priority in w.priorities)
              PlannerCommand(
                priority.name,
                () => w.navigate('priority:${priority.id}'),
                section: 'Projects',
                icon: Icons.circle_outlined,
                hint: 'Jump to',
              ),
            PlannerCommand('Toggle sidebar', w.toggleSidebar),
            PlannerCommand('Shutdown Day', () {
              w.shutdownDay();
            }),
            PlannerCommand('Create project', addProject),
          ]
        : [
            for (final t in w.tasks.where((t) => !t.done))
              PlannerCommand(
                t.title,
                () {
                  w.navigate(
                    t.projectId != null
                        ? 'project:${t.projectId}'
                        : t.scheduled != null
                        ? (sameDay(t.scheduled!, DateTime.now())
                              ? 'Today'
                              : 'Calendar')
                        : 'Inbox',
                  );
                  taskAction(t, 'edit');
                },
                section: 'Projects',
                icon: Icons.check_box_outline_blank,
                hint: 'Open',
              ),
          ];
    await showDialog<void>(
      context: context,
      builder: (context) => _Palette(
        items: items,
        scope: w.selected.startsWith('project:')
            ? 'slate / project / ${w.projectName(w.selected.substring(8))}'
            : 'slate / workspace / ${w.selected.toLowerCase()}',
      ),
    );
  }

  Future<void> taskAction(Task task, String action) async {
    if (action == 'menu') {
      final choice = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(task.title),
          children: [
            for (final entry in const [
              ('edit', 'Edit task'),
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
    if (action == 'delete') {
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
      return;
    }
    w.beginTaskEdit(
      task.id,
      field: action == 'edit' || action == 'editTitle' ? null : action,
    );
  }
}

class _StatusBar extends StatelessWidget {
  final WorkspaceController workspace;
  final TaskTimer timer;
  const _StatusBar({required this.workspace, required this.timer});
  String formatTime(int seconds) {
    final absolute = seconds.abs();
    final minutes = (absolute ~/ 60).toString().padLeft(2, '0');
    final remainder = (absolute % 60).toString().padLeft(2, '0');
    return '${seconds < 0 ? '-' : ''}$minutes:$remainder';
  }

  String taskTitle(Task task) =>
      workspace.tasks.where((t) => t.id == task.id).firstOrNull?.title ??
      task.title;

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
                  '■ ${formatTime(timer.remaining)}',
                  style: TextStyle(color: c['accent'], fontSize: 11),
                ),
              ),
            if (timer.task != null) ...[
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  taskTitle(timer.task!),
                  semanticsLabel: taskTitle(timer.task!),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(color: c['muted'], fontSize: 11),
                ),
              ),
            ],
            if (timer.task == null)
              Text(
                '[TIMER: IDLE]',
                style: TextStyle(color: c['muted'], fontSize: 10),
              ),
            if (timer.task == null) const Spacer(),
            const SizedBox(width: 12),
            Text(
              '[SYNC: ${workspace.syncState}]',
              style: TextStyle(color: c['accent'], fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}

class _Palette extends StatefulWidget {
  final List<PlannerCommand> items;
  final String scope;
  const _Palette({required this.items, required this.scope});
  @override
  State<_Palette> createState() => _PaletteState();
}

class _PaletteState extends State<_Palette> {
  final queryController = TextEditingController();
  final searchFocus = FocusNode();
  final listController = ScrollController();
  late final paletteRowKeys = <int, GlobalKey>{};
  int selectedIndex = 0;

  @override
  void dispose() {
    queryController.dispose();
    searchFocus.dispose();
    listController.dispose();
    super.dispose();
  }

  String get query => queryController.text.trim().toLowerCase();

  List<PlannerCommand> get filteredItems {
    final commandMode = query.startsWith('>');
    final search = commandMode ? query.substring(1).trim() : query;
    return widget.items.where((item) {
      if (commandMode && item.section != 'Actions') return false;
      return item.title.toLowerCase().contains(search);
    }).toList();
  }

  void moveSelection(int direction, List<PlannerCommand> items) {
    if (items.isEmpty) return;
    setState(
      () => selectedIndex = (selectedIndex + direction).clamp(
        0,
        items.length - 1,
      ),
    );
    final key = paletteRowKeys[selectedIndex];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && key?.currentContext != null) {
        Scrollable.ensureVisible(
          key!.currentContext!,
          duration: const Duration(milliseconds: 90),
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
    });
  }

  void execute(List<PlannerCommand> items) {
    if (items.isEmpty) return;
    final item = items[selectedIndex.clamp(0, items.length - 1)];
    Navigator.of(context).pop();
    item.run();
  }

  void activateCommand(PlannerCommand item, List<PlannerCommand> items) {
    selectedIndex = items.indexOf(item);
    execute(items);
  }

  KeyEventResult handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final items = filteredItems;
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      moveSelection(1, items);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      moveSelection(-1, items);
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.enter) {
      execute(items);
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.slate;
    final viewport = MediaQuery.sizeOf(context);
    final dialogWidth = (viewport.width - 48).clamp(280.0, 620.0);
    final dialogHeight = (viewport.height - 48).clamp(280.0, 500.0);
    final items = filteredItems;
    final grouped = <String, List<PlannerCommand>>{
      for (final section in ['Pages', 'Projects', 'Actions'])
        section: items.where((item) => item.section == section).toList(),
    };
    return Focus(
      onKeyEvent: handleKey,
      child: Dialog(
        backgroundColor: c['surface'],
        insetPadding: const EdgeInsets.all(24),
        shape: RoundedRectangleBorder(
          side: BorderSide(color: c['border']),
          borderRadius: BorderRadius.circular(6),
        ),
        child: SizedBox(
          width: dialogWidth,
          height: dialogHeight,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 14, 10),
                child: Row(
                  children: [
                    Icon(Icons.search, size: 19, color: c['muted']),
                    const SizedBox(width: 10),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: dialogWidth * 0.45),
                      child: Text(
                        widget.scope,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c['muted'], fontSize: 11),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: queryController,
                        focusNode: searchFocus,
                        autofocus: true,
                        onChanged: (_) => setState(() => selectedIndex = 0),
                        onSubmitted: (_) => execute(filteredItems),
                        style: const TextStyle(
                          fontFamily: 'JetBrains Mono',
                          fontSize: 11,
                        ),
                        decoration: const InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: 'Search or jump to ...',
                          hintStyle: TextStyle(
                            fontFamily: 'JetBrains Mono',
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),
                    if (queryController.text.isNotEmpty)
                      TextButton(
                        onPressed: () {
                          queryController.clear();
                          setState(() => selectedIndex = 0);
                          searchFocus.requestFocus();
                        },
                        style: TextButton.styleFrom(
                          minimumSize: Size.zero,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          'Clear  ⌫',
                          style: TextStyle(color: c['muted'], fontSize: 11),
                        ),
                      ),
                  ],
                ),
              ),
              Container(height: 1, color: c['border']),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    _KeycapHint(label: 'Tip'),
                    const SizedBox(width: 6),
                    Text(
                      'Type > for commands',
                      style: TextStyle(color: c['muted'], fontSize: 10),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Scrollbar(
                  controller: listController,
                  thumbVisibility: true,
                  thickness: 4,
                  radius: const Radius.circular(2),
                  child: ListView(
                    controller: listController,
                    padding: const EdgeInsets.fromLTRB(10, 2, 10, 10),
                    children: [
                      for (final section in ['Pages', 'Projects', 'Actions'])
                        if (grouped[section]!.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 10, 8, 5),
                            child: Text(
                              section.toUpperCase(),
                              style: TextStyle(
                                color: c['muted'],
                                fontSize: 10,
                                letterSpacing: 1.1,
                              ),
                            ),
                          ),
                          for (final item in grouped[section]!)
                            _PaletteRow(
                              key: paletteRowKeys.putIfAbsent(
                                items.indexOf(item),
                                () => GlobalKey(),
                              ),
                              item: item,
                              selected: items.indexOf(item) == selectedIndex,
                              onHover: () => setState(
                                () => selectedIndex = items.indexOf(item),
                              ),
                              onTap: () => activateCommand(item, items),
                            ),
                        ],
                      if (items.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            'No matching results',
                            style: TextStyle(color: c['muted']),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KeycapHint extends StatelessWidget {
  final String label;
  const _KeycapHint({required this.label});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
    decoration: BoxDecoration(
      border: Border.all(color: context.slate['border']),
      borderRadius: BorderRadius.circular(3),
    ),
    child: Text(
      label,
      style: TextStyle(color: context.slate['muted'], fontSize: 10),
    ),
  );
}

class _PaletteRow extends StatelessWidget {
  final PlannerCommand item;
  final bool selected;
  final VoidCallback onHover;
  final VoidCallback onTap;
  const _PaletteRow({
    super.key,
    required this.item,
    required this.selected,
    required this.onHover,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.slate;
    return MouseRegion(
      onEnter: (_) => onHover(),
      child: Material(
        color: selected ? c['highlight'] : Colors.transparent,
        borderRadius: BorderRadius.circular(4),
        child: InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Icon(
                  item.icon,
                  size: 17,
                  color: selected ? c['text'] : c['muted'],
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item.title,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? c['text'] : c['muted'],
                      fontSize: 13,
                    ),
                  ),
                ),
                Text(
                  item.hint,
                  style: TextStyle(color: c['muted'], fontSize: 10),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
