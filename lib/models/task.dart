class Task {
  final String id, title;
  final String? priorityId,
      projectId,
      section,
      milestoneId,
      todoistId,
      parentId;
  final List<String> labels;
  final DateTime? scheduled, deadline;
  final int? minutes;
  final int actualSeconds;
  final int? blockMinutes;
  final bool? _allDay;
  bool get allDay => _allDay ?? false;
  final int order;
  final bool done;
  final DateTime updated;

  const Task({
    required this.id,
    required this.title,
    required this.updated,
    this.priorityId,
    this.projectId,
    this.section,
    this.milestoneId,
    this.todoistId,
    this.parentId,
    this.labels = const [],
    this.scheduled,
    this.deadline,
    this.minutes,
    this.blockMinutes,
    bool allDay = false,
    this.actualSeconds = 0,
    this.order = 0,
    this.done = false,
  }) : _allDay = allDay;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'priorityId': priorityId,
    'projectId': projectId,
    'section': section,
    'milestoneId': milestoneId,
    'todoistId': todoistId,
    'parentId': parentId,
    'labels': labels,
    'scheduled': scheduled?.toIso8601String(),
    'deadline': deadline?.toIso8601String(),
    'minutes': minutes,
    'blockMinutes': blockMinutes,
    'allDay': allDay,
    'actualSeconds': actualSeconds,
    'order': order,
    'done': done,
    'updated': updated.toIso8601String(),
  };

  factory Task.fromJson(Map<String, dynamic> j) => Task(
    id: j['id'] as String,
    title: j['title'] as String,
    updated: DateTime.parse(j['updated'] as String),
    priorityId: j['priorityId'] as String?,
    projectId: j['projectId'] as String?,
    section: j['section'] as String?,
    milestoneId: j['milestoneId'] as String?,
    todoistId: j['todoistId'] as String?,
    parentId: j['parentId'] as String?,
    labels: List<String>.from(j['labels'] as List? ?? []),
    scheduled: DateTime.tryParse(j['scheduled'] as String? ?? ''),
    deadline: DateTime.tryParse(j['deadline'] as String? ?? ''),
    minutes: j['minutes'] as int?,
    blockMinutes: j['blockMinutes'] as int?,
    allDay: j['allDay'] as bool? ?? false,
    actualSeconds: j['actualSeconds'] as int? ?? 0,
    order: j['order'] as int? ?? 0,
    done: j['done'] as bool? ?? false,
  );

  Task change(Map<String, dynamic> fields) => Task.fromJson({
    ...toJson(),
    ...fields,
    'updated': DateTime.now().toUtc().toIso8601String(),
  });
}

class Priority {
  final String id, name;
  final int color, rank;
  const Priority(this.id, this.name, this.color, this.rank);
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'color': color,
    'rank': rank,
  };
  factory Priority.fromJson(Map<String, dynamic> j) => Priority(
    j['id'] as String,
    j['name'] as String,
    j['color'] as int,
    j['rank'] as int,
  );
}

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

List<(Task, int)> nestTasks(List<Task> tasks) {
  final ids = tasks.map((task) => task.id).toSet();
  final visited = <String>{};
  final result = <(Task, int)>[];
  void visit(Task task, int depth) {
    if (!visited.add(task.id)) return;
    result.add((task, depth));
    for (final child in tasks.where((t) => t.parentId == task.id)) {
      visit(child, depth + 1);
    }
  }

  for (final task in tasks.where((t) => !ids.contains(t.parentId))) {
    visit(task, 0);
  }
  for (final task in tasks) {
    if (!visited.contains(task.id)) visit(task, 0);
  }
  return result;
}

String dateText(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime? parseDate(String input, DateTime now) {
  final s = input.trim().toLowerCase();
  if (s == 'today') return DateTime(now.year, now.month, now.day);
  if (s == 'tomorrow') return DateTime(now.year, now.month, now.day + 1);
  const days = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
  if (s.startsWith('next ')) {
    final day = days.indexOf(
      s
          .substring(5)
          .trim()
          .substring(
            0,
            s.substring(5).trim().length < 3 ? s.substring(5).trim().length : 3,
          ),
    );
    if (day >= 0) {
      return DateTime(
        now.year,
        now.month,
        now.day +
            ((day + 1 - now.weekday + 7) % 7 == 0
                ? 7
                : (day + 1 - now.weekday + 7) % 7),
      );
    }
  }
  return DateTime.tryParse(s);
}
