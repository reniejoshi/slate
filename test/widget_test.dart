import 'package:flutter_test/flutter_test.dart';
import 'package:planner/models/task.dart';

void main() {
  test('task edits preserve identity and update fields', () {
    final task = Task(id: 'one', title: 'Capture', updated: DateTime.utc(2026));
    final edited = task.change({'done': true});
    expect(edited.id, task.id);
    expect(edited.done, isTrue);
    expect(Task.fromJson(edited.toJson()).title, 'Capture');
  });
  test('natural dates resolve against the supplied clock', () {
    final now = DateTime(2026, 12, 27);
    expect(parseDate('tomorrow', now), DateTime(2026, 12, 28));
    expect(parseDate('next mon', now), DateTime(2026, 12, 28));
  });
}
