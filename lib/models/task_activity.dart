enum TaskActivityType { added, edited, completed, reopened, deleted }

class TaskActivity {
  final String id, taskId, title;
  final String? projectId;
  final DateTime timestamp;
  final TaskActivityType type;

  const TaskActivity({
    required this.id,
    required this.taskId,
    required this.title,
    required this.projectId,
    required this.timestamp,
    required this.type,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'taskId': taskId,
    'title': title,
    'projectId': projectId,
    'timestamp': timestamp.toUtc().toIso8601String(),
    'type': type.name,
  };

  factory TaskActivity.fromJson(Map<String, dynamic> json) => TaskActivity(
    id: json['id'] as String,
    taskId: json['taskId'] as String,
    title: json['title'] as String,
    projectId: json['projectId'] as String?,
    timestamp: DateTime.parse(json['timestamp'] as String).toLocal(),
    type: TaskActivityType.values.byName(json['type'] as String),
  );
}
