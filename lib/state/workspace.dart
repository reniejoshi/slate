import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../data/repository.dart';
import '../models/task.dart';
import '../models/task_activity.dart';
import '../models/theme.dart';
import '../models/project_query.dart';

class WorkspaceController extends ChangeNotifier {
  final PlannerRepository repository;
  WorkspaceController(this.repository);
  final tasks = <Task>[];
  final activity = <TaskActivity>[];
  final priorities = <Priority>[];
  final projects = <Map<String, dynamic>>[];
  final milestones = <Map<String, dynamic>>[];
  final labels = <String>[];
  final views = <Map<String, dynamic>>[];
  final sections = <Map<String, dynamic>>[];
  final selectedTasks = <String>{};
  final collapsedTasks = <String>{};
  final collapsedSections = <String>{};
  String? focusedTaskId;
  String? keyboardTaskId;
  int keyboardDirection = 1;
  String? hoveredTaskId;
  String? editingTaskId;
  String? editingField;
  ({bool atTop, String section})? quickAdd;
  int quickAddRequest = 0;
  final _history = <({String page, String? view})>[(page: 'Inbox', view: null)];
  int _historyIndex = 0;
  String? selectionAnchor;
  Map<String, int> colors = Map.of(defaultColors);
  String token = '';
  String syncState = 'LOCAL';
  String selected = 'Inbox';
  bool sidebar = true;
  bool showCompleted = false;
  String layout = 'List';
  bool compactRows = false;
  String group = 'None';
  String sort = 'Manual';
  String slice = 'None';
  String? sliceValue;
  String viewQuery = '';
  final _querySaves = <String, Timer>{};
  final _queryWrites = <String, Future<void> Function()>{};
  bool _undoing = false;
  static const sliceFields = [
    'None',
    'Priority',
    'Date',
    'Deadline',
    'Section',
    'Labels',
    'Estimate',
    'Milestone',
  ];
  String? activeViewId;
  void refresh() => notifyListeners();
  void setSyncState(String value) {
    syncState = value;
    notifyListeners();
  }

  String newId() => const Uuid().v4();

  bool get canUndo => repository.canUndo;

  Future<T> _perform<T>(Future<T> Function() action) async {
    try {
      final result = await repository.recordChanges(action);
      await _loadActivity();
      return result;
    } finally {
      notifyListeners();
    }
  }

  Future<T> withoutUndo<T>(Future<T> Function() action) =>
      repository.withoutUndo(action);
  Future<T> performUndoable<T>(Future<T> Function() action) => _perform(action);

  Future<void> putTask(Task task) => _perform(() => _putTask(task));
  Future<void> deleteTask(Task task) => _perform(() => _deleteTask(task));
  Future<void> savePriority(Priority p) => _perform(() => _savePriority(p));
  Future<void> removePriority(Priority p, String? replacement) =>
      _perform(() => _removePriority(p, replacement));
  Future<void> reorderPriority(int from, int to) =>
      _perform(() => _reorderPriority(from, to));
  Future<void> addEntity(String kind, Map<String, dynamic> fields) =>
      _perform(() => _addEntity(kind, fields));
  Future<void> saveProject(Map<String, dynamic> project) =>
      _perform(() => _saveProject(project));
  Future<void> saveView(Map<String, dynamic> view) =>
      _perform(() => _saveView(view));
  Future<void> deleteView(String id) => _perform(() => _deleteView(id));
  Future<void> deleteProject(String id) => _perform(() => _deleteProject(id));
  Future<void> saveSettings() => _perform(_saveSettings);
  Future<void> shutdownDay() => _perform(_shutdownDay);
  Future<bool> addSection(String projectId, String name) =>
      _perform(() => _addSection(projectId, name));
  Future<void> useManualSort() => _perform(_useManualSort);
  Future<void> assignSelectedMilestone(String? id) =>
      _perform(() => _assignSelectedMilestone(id));
  Future<void> dropTask(
    Task dragged, {
    String? beforeId,
    Map<String, dynamic> fields = const {},
  }) => _perform(() => _dropTask(dragged, beforeId: beforeId, fields: fields));

  Future<bool> undo() async {
    if (_undoing) return false;
    _undoing = true;
    try {
      for (final timer in _querySaves.values) {
        timer.cancel();
      }
      _querySaves.clear();
      for (final write in _queryWrites.values.toList()) {
        await write();
      }
      if (!await repository.undo()) return false;
      final page = selected;
      final view = activeViewId;
      tasks.clear();
      priorities.clear();
      projects.clear();
      milestones.clear();
      views.clear();
      sections.clear();
      labels.clear();
      colors = Map.of(defaultColors);
      token = '';
      await load(seedDefaults: false);
      if (page.startsWith('project:') &&
          !projects.any((project) => project['id'] == page.substring(8))) {
        _navigate('Inbox');
      } else {
        _navigate(page, view);
      }
      return true;
    } finally {
      _undoing = false;
    }
  }

  Future<void> load({bool seedDefaults = true}) async {
    await _loadActivity();
    tasks.addAll((await repository.read('task')).map(Task.fromJson));
    priorities.addAll(
      (await repository.read('priority')).map(Priority.fromJson),
    );
    if (priorities.isEmpty && seedDefaults) {
      const names = ['Must', 'Should', 'Could', 'Upkeep', 'Busywork'];
      const shades = [
        0xffbf616a,
        0xffd08770,
        0xffebcb8b,
        0xff88c0d0,
        0xffb48ead,
      ];
      for (var i = 0; i < names.length; i++) {
        final p = Priority(newId(), names[i], shades[i], i);
        priorities.add(p);
        await repository.save('priority', p.id, p.toJson());
      }
    }
    priorities.sort((a, b) => a.rank.compareTo(b.rank));
    projects.addAll(await repository.read('project'));
    milestones.addAll(await repository.read('milestone'));
    views.addAll(await repository.read('view'));
    sections.addAll(await repository.read('section'));
    final settings = await repository.read('settings');
    if (settings.isNotEmpty) {
      final s = settings.first;
      colors = {
        ...defaultColors,
        ...Map<String, int>.from(s['colors'] as Map? ?? {}),
      };
      labels.addAll(List<String>.from(s['labels'] as List? ?? []));
      token = s['token'] as String? ?? '';
    }
    notifyListeners();
  }

  Future<void> _loadActivity() async {
    final entries =
        (await repository.read('activity')).map(TaskActivity.fromJson).toList()
          ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    activity
      ..clear()
      ..addAll(entries);
  }

  Priority? priority(String? id) {
    for (final p in priorities) {
      if (p.id == id) return p;
    }
    return null;
  }

  String projectName(String? id) =>
      projects.where((p) => p['id'] == id).firstOrNull?['name'] as String? ??
      '';

  Color? projectColor(String? id) {
    if (id == null) return null;
    final project = projects.where((p) => p['id'] == id).firstOrNull;
    final hex = (project?['color'] as String?)?.trim().replaceFirst('#', '');
    if (hex == null || hex.length != 6) return null;
    final rgb = int.tryParse(hex, radix: 16);
    return rgb == null ? null : Color(0xff000000 | rgb);
  }

  void navigate(String name) {
    _visit(name, null);
  }

  void selectProjectView(String? id) {
    _visit(selected, id);
  }

  void cycleView({bool backward = false}) {
    final pages = <({String page, String? view})>[
      for (final page in ['Inbox', 'Today', 'Calendar', 'Milestones', 'Log'])
        (page: page, view: null),
      for (final project in projects) ...[
        (page: 'project:${project['id']}', view: null),
        for (final view in views.where((v) => v['projectId'] == project['id']))
          (page: 'project:${project['id']}', view: view['id'] as String),
      ],
      for (final priority in priorities)
        (page: 'priority:${priority.id}', view: null),
      (page: 'Preferences', view: null),
    ];
    final index = pages.indexOf((page: selected, view: activeViewId));
    final next =
        pages[((index < 0 ? 0 : index) + (backward ? -1 : 1)) % pages.length];
    _visit(next.page, next.view);
  }

  void _visit(String name, String? view) {
    final location = (page: name, view: view);
    if (_history[_historyIndex] != location) {
      _history.removeRange(_historyIndex + 1, _history.length);
      _history.add(location);
      _historyIndex = _history.length - 1;
    }
    _navigate(name, view);
  }

  void navigateBack() {
    if (_historyIndex > 0) {
      final location = _history[--_historyIndex];
      _navigate(location.page, location.view);
    }
  }

  void navigateForward() {
    if (_historyIndex + 1 < _history.length) {
      final location = _history[++_historyIndex];
      _navigate(location.page, location.view);
    }
  }

  void toggleSubtasks(String id) {
    if (!collapsedTasks.remove(id)) collapsedTasks.add(id);
    notifyListeners();
  }

  List<(Task, int)> visibleTaskTree(List<Task> source) {
    final result = <(Task, int)>[];
    int? hiddenBelow;
    for (final entry in nestTasks(source)) {
      final depth = entry.$2;
      if (hiddenBelow != null && depth > hiddenBelow) continue;
      hiddenBelow = null;
      result.add(entry);
      if (collapsedTasks.contains(entry.$1.id)) hiddenBelow = depth;
    }
    return result;
  }

  void _navigate(String name, [String? viewId]) {
    selected = name;
    activeViewId = null;
    selectedTasks.clear();
    focusedTaskId = null;
    keyboardTaskId = null;
    collapsedSections.clear();
    hoveredTaskId = null;
    editingTaskId = null;
    editingField = null;
    quickAdd = null;
    selectionAnchor = null;
    showCompleted = false;
    layout = 'List';
    compactRows = false;
    group = 'None';
    sort = 'Manual';
    slice = 'None';
    sliceValue = null;
    viewQuery = '';
    if (name.startsWith('project:')) {
      final project = projects
          .where((p) => p['id'] == name.substring(8))
          .firstOrNull;
      final view = views
          .where(
            (v) => v['id'] == viewId && v['projectId'] == name.substring(8),
          )
          .firstOrNull;
      activeViewId = view?['id'] as String?;
      final settings = view ?? project;
      layout = settings?['layout'] as String? ?? 'List';
      compactRows = settings?['compactRows'] as bool? ?? false;
      group = settings?['group'] as String? ?? 'None';
      sort = settings?['sort'] as String? ?? 'Manual';
      slice = settings?['slice'] as String? ?? 'None';
      viewQuery = settings?['query'] as String? ?? '';
    }
    notifyListeners();
  }

  void beginTaskEdit(String id, {String? field}) {
    editingTaskId = id;
    editingField = field;
    notifyListeners();
  }

  void moveProjectFocus(int direction) {
    final tasks = visible;
    final sections = group == 'None' && selected.startsWith('project:')
        ? displayProjectSections(selected.substring(8))
        : tasks.map(sectionFor).toSet().toList();
    final ordered = [
      for (final section in sections)
        if (!collapsedSections.contains(section))
          for (final entry in visibleTaskTree(
            tasks.where((t) => sectionFor(t) == section).toList(),
          ))
            entry.$1,
    ];
    if (ordered.isEmpty) return;
    final index = ordered.indexWhere((task) => task.id == keyboardTaskId);
    final next = index < 0
        ? (direction > 0 ? 0 : ordered.length - 1)
        : (index + direction).clamp(0, ordered.length - 1);
    keyboardTaskId = ordered[next].id;
    keyboardDirection = direction;
    notifyListeners();
  }

  void toggleSection(String name) {
    if (!collapsedSections.remove(name)) {
      collapsedSections.add(name);
      if (keyboardTask != null && sectionFor(keyboardTask!) == name) {
        keyboardTaskId = null;
      }
    }
    notifyListeners();
  }

  Task? get keyboardTask =>
      tasks.where((t) => t.id == keyboardTaskId).firstOrNull;

  void endTaskEdit(String id) {
    if (editingTaskId != id) return;
    editingTaskId = null;
    editingField = null;
    notifyListeners();
  }

  String sectionFor(Task task) {
    if (group == 'Label') return task.labels.firstOrNull ?? 'No label';
    if (group == 'Milestone') {
      return milestones
                  .where((m) => m['id'] == task.milestoneId)
                  .firstOrNull?['name']
              as String? ??
          'No milestone';
    }
    if (group == 'Priority') {
      return priority(task.priorityId)?.name ?? 'No Priority';
    }
    if (group == 'Date') {
      return task.scheduled == null ? 'Unscheduled' : dateText(task.scheduled!);
    }
    return selected.startsWith('project:') ? task.section ?? '' : '';
  }

  void openQuickTask({required bool atTop}) {
    quickAddRequest++;
    final names = layout == 'Board' && selected.startsWith('project:')
        ? projectSections(selected.substring(8))
        : layout == 'Table'
        ? <String>[]
        : selected.startsWith('project:') && group == 'None'
        ? projectSections(selected.substring(8))
        : visible.map(sectionFor).toSet().toList();
    final current = currentTask;
    final currentSection =
        current != null && visible.any((t) => t.id == current.id)
        ? sectionFor(current)
        : null;
    final target = layout == 'Board' || layout == 'Table'
        ? null
        : currentSection != null && names.contains(currentSection)
        ? currentSection
        : null;
    quickAdd = (
      atTop: atTop,
      section:
          target ??
          (names.isEmpty
              ? ''
              : layout == 'Board' || atTop
              ? names.first
              : names.last),
    );
    notifyListeners();
  }

  void closeQuickTask() {
    quickAdd = null;
    notifyListeners();
  }

  void toggleTaskSelection(String id) {
    final ids = visible.map((t) => t.id).toList();
    final from = ids.indexOf(selectionAnchor ?? '');
    final to = ids.indexOf(id);
    if (selectedTasks.contains(id)) {
      selectedTasks.remove(id);
    } else if (selectedTasks.isNotEmpty && from >= 0 && to >= 0 && from != to) {
      final start = from < to ? from : to;
      final end = from > to ? from : to;
      selectedTasks.addAll(ids.sublist(start, end + 1));
    } else {
      selectedTasks.add(id);
    }
    selectionAnchor = id;
    notifyListeners();
  }

  Future<void> _assignSelectedMilestone(String? id) async {
    for (final task in List<Task>.of(tasks)) {
      if (selectedTasks.contains(task.id)) {
        await edit(task, {'milestoneId': id});
      }
    }
    selectedTasks.clear();
    notifyListeners();
  }

  void toggleCompleted() {
    showCompleted = !showCompleted;
    notifyListeners();
  }

  void toggleSidebar() {
    sidebar = !sidebar;
    notifyListeners();
  }

  Future<void> _putTask(Task task) async {
    await repository.save('task', task.id, task.toJson());
    final index = tasks.indexWhere((t) => t.id == task.id);
    if (index < 0) {
      tasks.add(task);
    } else {
      tasks[index] = task;
    }
    notifyListeners();
  }

  Future<void> addTask(
    String title, {
    String? projectId,
    String? section,
    String? milestoneId,
    bool? atTop,
    DateTime? scheduled,
    bool allDay = false,
    String? priorityId,
    int? minutes,
    int? blockMinutes,
  }) => putTask(
    Task(
      id: newId(),
      title: title,
      updated: DateTime.now().toUtc(),
      projectId: projectId,
      section: section,
      milestoneId: milestoneId,
      scheduled: scheduled,
      allDay: allDay,
      priorityId: priorityId,
      minutes: minutes,
      blockMinutes: blockMinutes,
      order: tasks.isEmpty
          ? 0
          : atTop == true
          ? tasks.map((t) => t.order).reduce((a, b) => a < b ? a : b) - 1
          : tasks.map((t) => t.order).reduce((a, b) => a > b ? a : b) + 1,
    ),
  );

  Task? get hoveredTask =>
      tasks.where((task) => task.id == hoveredTaskId).firstOrNull;

  Task? get currentTask {
    final id = hoveredTaskId ?? focusedTaskId ?? selectedTasks.firstOrNull;
    return tasks.where((task) => task.id == id).firstOrNull;
  }

  List<String> projectSections(String projectId) {
    final saved = sections.where((s) => s['projectId'] == projectId).toList()
      ..sort((a, b) => (a['order'] as int).compareTo(b['order'] as int));
    final projectTasks = tasks.where((t) => t.projectId == projectId);
    return {
      if (projectTasks.any((t) => t.section == null)) '',
      for (final section in saved) section['name'] as String,
      for (final task in projectTasks)
        if (task.section != null) task.section!,
    }.toList();
  }

  List<String> displayProjectSections(String projectId) {
    final sections = projectSections(projectId);
    if (slice == 'None' || sliceValue == null) return sections;
    final shown = visible.map((task) => task.section ?? '').toSet();
    return sections.where(shown.contains).toList();
  }

  Future<bool> _addSection(String projectId, String name) async {
    final trimmed = name.trim();
    final existing = projectSections(projectId);
    if (trimmed.isEmpty ||
        existing.any((s) => s.toLowerCase() == trimmed.toLowerCase())) {
      return false;
    }
    for (final name in existing.where((name) => name.isNotEmpty)) {
      if (sections.any(
        (s) => s['projectId'] == projectId && s['name'] == name,
      )) {
        continue;
      }
      final section = <String, dynamic>{
        'id': newId(),
        'projectId': projectId,
        'name': name,
        'order': sections.where((s) => s['projectId'] == projectId).length,
      };
      await repository.save('section', section['id'] as String, section);
      sections.add(section);
    }
    final section = <String, dynamic>{
      'id': newId(),
      'projectId': projectId,
      'name': trimmed,
      'order': sections.where((s) => s['projectId'] == projectId).length,
    };
    await repository.save('section', section['id'] as String, section);
    sections.add(section);
    if (selected == 'project:$projectId' && group != 'None') {
      group = 'None';
      final view = views.where((v) => v['id'] == activeViewId).firstOrNull;
      if (view != null) {
        await saveView({...view, 'group': group});
      } else {
        final project = projects.where((p) => p['id'] == projectId).firstOrNull;
        if (project != null) await saveProject({...project, 'group': group});
      }
    }
    notifyListeners();
    return true;
  }

  Future<void> _useManualSort() async {
    if (sort == 'Manual') return;
    sort = 'Manual';
    final view = views.where((v) => v['id'] == activeViewId).firstOrNull;
    if (view != null) {
      await saveView({...view, 'sort': sort});
    } else if (selected.startsWith('project:')) {
      final project = projects
          .where((p) => p['id'] == selected.substring(8))
          .firstOrNull;
      if (project != null) await saveProject({...project, 'sort': sort});
    }
    notifyListeners();
  }

  Future<void> edit(Task task, Map<String, dynamic> fields) =>
      putTask(task.change(fields));
  Future<void> _deleteTask(Task task) async {
    if (task.todoistId != null) {
      await repository.save('tombstone', 'deleted:${task.todoistId}', {
        'id': task.todoistId,
        'deleted': DateTime.now().toUtc().toIso8601String(),
      });
    }
    await repository.remove(task.id);
    tasks.removeWhere((t) => t.id == task.id);
    notifyListeners();
  }

  Future<void> _savePriority(Priority p) async {
    await repository.save('priority', p.id, p.toJson());
    priorities.removeWhere((x) => x.id == p.id);
    priorities.add(p);
    priorities.sort((a, b) => a.rank.compareTo(b.rank));
    notifyListeners();
  }

  Future<void> _removePriority(Priority p, String? replacement) async {
    for (final t in List<Task>.of(tasks)) {
      if (t.priorityId == p.id) await edit(t, {'priorityId': replacement});
    }
    await repository.remove(p.id);
    priorities.removeWhere((x) => x.id == p.id);
    notifyListeners();
  }

  Future<void> _reorderPriority(int from, int to) async {
    final ordered = List<Priority>.of(priorities);
    final moved = ordered.removeAt(from);
    ordered.insert(to, moved);
    for (var i = 0; i < ordered.length; i++) {
      final old = ordered[i];
      ordered[i] = Priority(old.id, old.name, old.color, i);
      await repository.save('priority', old.id, ordered[i].toJson());
    }
    priorities
      ..clear()
      ..addAll(ordered);
    notifyListeners();
  }

  Future<void> _addEntity(String kind, Map<String, dynamic> fields) async {
    final item = {'id': newId(), ...fields};
    await repository.save(kind, item['id'] as String, item);
    (kind == 'project'
            ? projects
            : kind == 'milestone'
            ? milestones
            : views)
        .add(item);
    notifyListeners();
  }

  Future<void> _saveProject(Map<String, dynamic> project) async {
    final id = project['id'] as String;
    await repository.save('project', id, project);
    final index = projects.indexWhere((p) => p['id'] == id);
    if (index < 0) {
      projects.add(project);
    } else {
      projects[index] = project;
    }
    notifyListeners();
  }

  Future<void> _saveView(Map<String, dynamic> view) async {
    final id = view['id'] as String;
    await repository.save('view', id, view);
    final index = views.indexWhere((v) => v['id'] == id);
    if (index >= 0) views[index] = view;
    notifyListeners();
  }

  Future<void> _deleteView(String id) async {
    final wasActive = activeViewId == id;
    await repository.remove(id);
    views.removeWhere((view) => view['id'] == id);
    if (wasActive) {
      activeViewId = null;
      final project = projects
          .where((p) => 'project:${p['id']}' == selected)
          .firstOrNull;
      layout = project?['layout'] as String? ?? 'List';
      group = project?['group'] as String? ?? 'None';
      sort = project?['sort'] as String? ?? 'Manual';
      slice = project?['slice'] as String? ?? 'None';
      sliceValue = null;
      viewQuery = project?['query'] as String? ?? '';
    }
    notifyListeners();
  }

  Future<void> _deleteProject(String id) async {
    for (final section
        in sections.where((s) => s['projectId'] == id).toList()) {
      await repository.remove(section['id'] as String);
      sections.remove(section);
    }
    for (final task in List<Task>.of(tasks)) {
      if (task.projectId == id) await edit(task, {'projectId': null});
    }
    for (final view in List<Map<String, dynamic>>.of(views)) {
      if (view['projectId'] == id) {
        await repository.remove(view['id'] as String);
        views.remove(view);
      }
    }
    await repository.remove(id);
    projects.removeWhere((p) => p['id'] == id);
    if (selected == 'project:$id') navigate('Inbox');
    notifyListeners();
  }

  Future<void> _saveSettings() async {
    await repository.save('settings', 'settings', {
      'id': 'settings',
      'colors': colors,
      'labels': labels,
      'token': token,
    });
    notifyListeners();
  }

  Future<void> _shutdownDay() async {
    final now = DateTime.now();
    for (final t in List<Task>.of(tasks)) {
      if (!t.done && t.scheduled != null && sameDay(t.scheduled!, now)) {
        await edit(t, {'scheduled': null, 'projectId': null, 'section': null});
      }
    }
  }

  List<Task> get visible => slice == 'None' || sliceValue == null
      ? unslicedVisible
      : unslicedVisible
            .where((task) => sliceKeys(task).contains(sliceValue))
            .toList();

  List<String> sliceKeys(Task task) {
    final values = switch (slice) {
      'Priority' => [task.priorityId ?? ''],
      'Date' => [
        task.scheduled == null ? '' : dateText(task.scheduled!.toLocal()),
      ],
      'Deadline' => [
        task.deadline == null ? '' : dateText(task.deadline!.toLocal()),
      ],
      'Section' => [task.section ?? ''],
      'Labels' => task.labels.isEmpty ? [''] : task.labels,
      'Estimate' => [if (task.minutes != null) task.minutes.toString() else ''],
      'Milestone' => [task.milestoneId ?? ''],
      _ => <String>[],
    };
    return values;
  }

  String sliceLabel(String key) {
    if (key.isEmpty) return 'No value';
    return switch (slice) {
      'Priority' => priority(key)?.name ?? key,
      'Milestone' =>
        milestones.where((m) => m['id'] == key).firstOrNull?['name']
                as String? ??
            key,
      'Estimate' => '${key}m',
      _ => key,
    };
  }

  Map<String, int> get sliceCounts {
    final counts = <String, int>{};
    for (final task in unslicedVisible) {
      for (final key in sliceKeys(task).toSet()) {
        counts.update(key, (count) => count + 1, ifAbsent: () => 1);
      }
    }
    return counts;
  }

  void selectSlice(String? value) {
    sliceValue = value;
    notifyListeners();
  }

  Future<void> setSlice(String field) async {
    configure(slice: field);
    if (!selected.startsWith('project:')) return;
    final view = views.where((v) => v['id'] == activeViewId).firstOrNull;
    if (view != null) {
      await saveView({...view, 'slice': field});
    } else {
      final project = projects
          .where((p) => p['id'] == selected.substring(8))
          .firstOrNull;
      if (project != null) await saveProject({...project, 'slice': field});
    }
  }

  Future<void> setViewSetting(String setting, String value) async {
    configure(
      layout: setting == 'layout' ? value : null,
      group: setting == 'group' ? value : null,
      sort: setting == 'sort' ? value : null,
      slice: setting == 'slice' ? value : null,
    );
    if (!selected.startsWith('project:')) return;
    final view = views.where((v) => v['id'] == activeViewId).firstOrNull;
    if (view != null) {
      await saveView({...view, setting: value});
    } else {
      final project = projects
          .where((p) => 'project:${p['id']}' == selected)
          .firstOrNull;
      if (project != null) await saveProject({...project, setting: value});
    }
  }

  Future<void> setCompactRows(bool value) async {
    compactRows = value;
    notifyListeners();
    if (!selected.startsWith('project:')) return;
    final view = views.where((v) => v['id'] == activeViewId).firstOrNull;
    if (view != null) {
      await saveView({...view, 'compactRows': value});
    } else {
      final project = projects
          .where((p) => p['id'] == selected.substring(8))
          .firstOrNull;
      if (project != null)
        await saveProject({...project, 'compactRows': value});
    }
  }

  void setViewQuery(String query) {
    if (query == viewQuery || !selected.startsWith('project:')) return;
    viewQuery = query;
    final viewIndex = views.indexWhere((v) => v['id'] == activeViewId);
    final projectIndex = projects.indexWhere(
      (p) => 'project:${p['id']}' == selected,
    );
    if (viewIndex < 0 && projectIndex < 0) return;
    final isView = viewIndex >= 0;
    final entries = isView ? views : projects;
    final index = isView ? viewIndex : projectIndex;
    final entry = {...entries[index], 'query': query};
    entries[index] = entry;
    final id = entry['id'] as String;
    _querySaves.remove(id)?.cancel();
    Future<void> write() async {
      _querySaves.remove(id);
      _queryWrites.remove(id);
      final latest = entries.where((item) => item['id'] == id).firstOrNull;
      if (latest == null) return;
      try {
        await _perform(
          () => repository.save(isView ? 'view' : 'project', id, latest),
        );
      } catch (error, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(exception: error, stack: stack),
        );
      }
    }

    _queryWrites[id] = write;
    _querySaves[id] = Timer(const Duration(milliseconds: 400), write);
    notifyListeners();
  }

  Map<String, List<String>> queryFields(Task task) {
    final date = task.scheduled == null
        ? ''
        : dateText(task.scheduled!.toLocal());
    final today = dateText(DateTime.now());
    return {
      'title': [task.title],
      'priority': [priority(task.priorityId)?.name ?? ''],
      'label': task.labels,
      'labels': task.labels,
      'section': [task.section ?? ''],
      'date': [
        date,
        if (date == today) ...['today', '@today'],
      ],
      'deadline': [
        task.deadline == null ? '' : dateText(task.deadline!.toLocal()),
      ],
      'estimate': [if (task.minutes != null) task.minutes.toString() else ''],
      'milestone': [
        milestones
                    .where((m) => m['id'] == task.milestoneId)
                    .firstOrNull?['name']
                as String? ??
            '',
      ],
      'is': task.done
          ? ['closed', 'completed', 'done']
          : ['open', 'unfinished'],
    };
  }

  List<Task> get unslicedVisible {
    final now = DateTime.now();
    final projectQuery = ProjectQuery(viewQuery);
    final project = selected.startsWith('project:');
    final result = tasks.where((t) {
      if (t.done && !showCompleted && !(project && projectQuery.includesClosed))
        return false;
      if (selected == 'Inbox') {
        return t.projectId == null && t.scheduled == null;
      }
      if (selected == 'Today') {
        return t.scheduled != null && sameDay(t.scheduled!, now);
      }
      if (selected == 'Calendar') return t.scheduled != null;
      if (selected.startsWith('priority:')) {
        return t.priorityId == selected.substring(9);
      }
      if (selected.startsWith('project:')) {
        return t.projectId == selected.substring(8) &&
            projectQuery.matches(queryFields(t));
      }
      if (selected.startsWith('milestone:')) {
        return t.milestoneId == selected.substring(10);
      }
      return false;
    }).toList();
    result.sort((a, b) {
      if (sort == 'Manual') {
        final comparison = a.order.compareTo(b.order);
        return comparison != 0
            ? comparison
            : tasks.indexOf(a).compareTo(tasks.indexOf(b));
      }
      if (sort == 'Title') return a.title.compareTo(b.title);
      if (sort == 'Date') {
        return (a.scheduled ?? DateTime(9999)).compareTo(
          b.scheduled ?? DateTime(9999),
        );
      }
      return (priority(a.priorityId)?.rank ?? 999).compareTo(
        priority(b.priorityId)?.rank ?? 999,
      );
    });
    return result;
  }

  void configure({String? layout, String? group, String? sort, String? slice}) {
    this.layout = layout ?? this.layout;
    this.group = group ?? this.group;
    this.sort = sort ?? this.sort;
    if (slice != null && slice != this.slice) {
      this.slice = slice;
      sliceValue = null;
    }
    notifyListeners();
  }

  Future<void> _dropTask(
    Task dragged, {
    String? beforeId,
    Map<String, dynamic> fields = const {},
  }) async {
    if (dragged.id == beforeId) return;
    final remaining = List<Task>.of(tasks)
      ..sort((a, b) {
        final comparison = a.order.compareTo(b.order);
        return comparison != 0
            ? comparison
            : tasks.indexOf(a).compareTo(tasks.indexOf(b));
      });
    final shown = visible;
    final shownIds = shown.map((t) => t.id).toSet();
    final ordered = [
      ...shown,
      ...remaining.where((t) => !shownIds.contains(t.id)),
    ];
    final current = ordered.where((t) => t.id == dragged.id).firstOrNull;
    if (current == null) return;
    ordered.remove(current);
    final index = beforeId == null
        ? -1
        : ordered.indexWhere((t) => t.id == beforeId);
    ordered.insert(index < 0 ? ordered.length : index, current);
    sort = 'Manual';
    for (var i = 0; i < ordered.length; i++) {
      final task = ordered[i];
      final changes = <String, dynamic>{
        if (task.id == dragged.id) ...fields,
        'order': i,
      };
      if (task.order != i || (task.id == dragged.id && fields.isNotEmpty)) {
        await edit(task, changes);
      }
    }
    if (selected.startsWith('project:')) {
      final project = projects
          .where((p) => p['id'] == selected.substring(8))
          .firstOrNull;
      final view = views.where((v) => v['id'] == activeViewId).firstOrNull;
      if (view != null) {
        await saveView({...view, 'sort': 'Manual'});
      } else if (project != null) {
        await saveProject({...project, 'sort': 'Manual'});
      }
    }
    notifyListeners();
  }
}

class TaskTimer extends ChangeNotifier {
  final WorkspaceController workspace;
  final Future<int?> Function(Task) requestEstimate;
  TaskTimer(this.workspace, {required this.requestEstimate}) {
    workspace.addListener(_checkTask);
  }

  Timer? _ticker;
  DateTime? started;
  Task? task;
  String? _lastTaskId;
  Task? get mostRecentTask {
    final latest = workspace.tasks
        .where((t) => t.id == _lastTaskId)
        .firstOrNull;
    return latest == null || latest.done ? null : latest;
  }

  int _accumulated = 0;
  bool _starting = false;
  bool get playing => started != null;
  bool isPlaying(Task t) => task?.id == t.id && playing;
  int get elapsed =>
      _accumulated +
      (started == null ? 0 : DateTime.now().difference(started!).inSeconds);
  int get remaining => (task?.minutes ?? 0) * 60 - elapsed;

  Future<void> toggle(Task t) async {
    if (_starting) return;
    final latest = workspace.tasks.where((task) => task.id == t.id).firstOrNull;
    if (latest == null || latest.done) return;
    t = latest;
    if (task?.id != t.id) {
      await start(t);
    } else if (playing) {
      pause();
    } else {
      _starting = true;
      try {
        final updated = await _ensureEstimate(t);
        if (updated == null) return;
        task = updated;
        _resume();
      } finally {
        _starting = false;
      }
    }
  }

  Future<Task?> _ensureEstimate(Task t) async {
    var latest = workspace.tasks.where((task) => task.id == t.id).firstOrNull;
    if (latest == null || latest.done) return null;
    if ((latest.minutes ?? 0) > 0) return latest;
    final minutes = await requestEstimate(latest);
    if (minutes == null || minutes <= 0) return null;
    latest = workspace.tasks.where((task) => task.id == t.id).firstOrNull;
    if (latest == null || latest.done) return null;
    await workspace.edit(latest, {'minutes': minutes});
    return workspace.tasks
        .where((task) => task.id == t.id && !task.done)
        .firstOrNull;
  }

  Future<void> start(Task t) async {
    if (_starting) return;
    _starting = true;
    try {
      final latest = await _ensureEstimate(t);
      if (latest == null) return;
      if (task != null) await stop();
      task = latest;
      _lastTaskId = latest.id;
      _accumulated = 0;
      _resume();
    } finally {
      _starting = false;
    }
  }

  void _resume() {
    if (task == null || playing) return;
    started = DateTime.now();
    var previous = remaining;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final current = remaining;
      if (previous > 0 && current <= 0) {
        SystemSound.play(SystemSoundType.alert);
      }
      previous = current;
      notifyListeners();
    });
    notifyListeners();
  }

  void pause() {
    if (!playing) return;
    _accumulated = elapsed;
    started = null;
    _ticker?.cancel();
    notifyListeners();
  }

  void _checkTask() {
    final current = task;
    if (current == null) return;
    final latest = workspace.tasks.where((t) => t.id == current.id).firstOrNull;
    if (latest == null || latest.done) stop();
  }

  Future<void> stop() async {
    final current = task;
    final seconds = elapsed;
    _ticker?.cancel();
    task = null;
    started = null;
    _accumulated = 0;
    notifyListeners();
    if (current != null) {
      final latest = workspace.tasks
          .where((t) => t.id == current.id)
          .firstOrNull;
      if (latest != null) {
        await workspace.edit(latest, {'actualSeconds': seconds});
      }
    }
  }

  @override
  void dispose() {
    workspace.removeListener(_checkTask);
    _ticker?.cancel();
    super.dispose();
  }
}
