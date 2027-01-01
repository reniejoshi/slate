import 'package:flutter/material.dart';

typedef ScheduleTime = ({TimeOfDay? time});

Future<ScheduleTime?> chooseScheduleTime(
  BuildContext context,
  TimeOfDay initial,
) => showDialog<ScheduleTime>(
  context: context,
  builder: (_) => _TimeInput(initial: initial),
);

class _TimeInput extends StatefulWidget {
  final TimeOfDay initial;
  const _TimeInput({required this.initial});

  @override
  State<_TimeInput> createState() => _TimeInputState();
}

class _TimeInputState extends State<_TimeInput> {
  final form = GlobalKey<FormState>();
  TimeOfDay? value;

  @override
  void initState() {
    super.initState();
    value = widget.initial;
  }

  TimeOfDay? parseTime(String input) {
    final parts = input.trim().split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59)
      return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Schedule time'),
    content: Form(
      key: form,
      child: TextFormField(
        autofocus: true,
        initialValue:
            widget.initial.hour.toString().padLeft(2, '0') +
            ':' +
            widget.initial.minute.toString().padLeft(2, '0'),
        decoration: const InputDecoration(labelText: 'Time (HH:mm)'),
        validator: (text) =>
            parseTime(text ?? '') == null ? 'Enter a valid time' : null,
        onChanged: (text) => value = parseTime(text),
        onFieldSubmitted: (_) => submit(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, (time: null)),
        child: const Text('Skip'),
      ),
      TextButton(onPressed: submit, child: const Text('Set time')),
    ],
  );

  void submit() {
    if (form.currentState!.validate()) Navigator.pop(context, (time: value));
  }
}
