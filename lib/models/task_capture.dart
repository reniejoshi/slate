import 'task.dart';

class TaskCapture {
  final String title;
  final String? priorityId, projectId;
  final int? minutes;
  const TaskCapture(this.title, this.priorityId, this.projectId, this.minutes);

  factory TaskCapture.parse(
    String input,
    List<Priority> priorities,
    List<Map<String, dynamic>> projects,
  ) {
    var title = input.trim();
    String? priorityId;
    String? projectId;
    for (final priority in [
      ...priorities,
    ]..sort((a, b) => b.name.length.compareTo(a.name.length))) {
      final pattern = RegExp(
        '(?:^|\\s)!${RegExp.escape(priority.name)}(?=\\s|\$)',
        caseSensitive: false,
      );
      if (pattern.hasMatch(title)) {
        priorityId = priority.id;
        title = title.replaceAll(pattern, ' ');
        break;
      }
    }
    for (final project
        in [...projects]..sort(
          (a, b) => (b['name'] as String).length.compareTo(
            (a['name'] as String).length,
          ),
        )) {
      final pattern = RegExp(
        '(?:^|\\s)#${RegExp.escape(project['name'] as String)}(?=\\s|\$)',
        caseSensitive: false,
      );
      if (pattern.hasMatch(title)) {
        projectId = project['id'] as String;
        title = title.replaceAll(pattern, ' ');
        break;
      }
    }
    final duration = RegExp(
      r'(?:^|\s)(?:(\d+)h(?:\s*(\d+)m)?|(\d+)m)(?=\s|$)',
      caseSensitive: false,
    ).firstMatch(title);
    int? minutes;
    if (duration != null) {
      minutes =
          (int.tryParse(duration.group(1) ?? '') ?? 0) * 60 +
          (int.tryParse(duration.group(2) ?? duration.group(3) ?? '') ?? 0);
      title = title.replaceRange(duration.start, duration.end, ' ');
    }
    return TaskCapture(
      title.trim().replaceAll(RegExp(r'\s+'), ' '),
      priorityId,
      projectId,
      minutes != null && minutes > 0 ? minutes : null,
    );
  }
}
