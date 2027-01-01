import 'package:flutter/material.dart';

import '../../models/task.dart';
import '../../models/task_duration.dart';

Future<int?> promptForDuration(BuildContext context, Task task) =>
    showDialog<int>(
      context: context,
      builder: (_) => _DurationPrompt(task: task),
    );

class _DurationPrompt extends StatefulWidget {
  final Task task;
  const _DurationPrompt({required this.task});

  @override
  State<_DurationPrompt> createState() => _DurationPromptState();
}

class _DurationPromptState extends State<_DurationPrompt> {
  final form = GlobalKey<FormState>();
  String input = '';

  void submit() {
    if (form.currentState!.validate()) {
      Navigator.pop(context, parseTaskDuration(input));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Set a time estimate'),
    content: SizedBox(
      width: 320,
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.task.title),
            const SizedBox(height: 12),
            TextFormField(
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Duration',
                hintText: 'e.g. 25m or 1h 15m',
              ),
              onChanged: (value) => input = value,
              onFieldSubmitted: (_) => submit(),
              validator: (value) => parseTaskDuration(value ?? '') == null
                  ? 'Enter a positive duration'
                  : null,
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: submit, child: const Text('Start timer')),
    ],
  );
}
