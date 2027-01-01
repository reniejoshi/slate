import 'package:flutter/material.dart';

import '../../models/task.dart';
import '../../models/theme.dart';

class DateLabel extends StatelessWidget {
  final DateTime date;
  final String prefix;
  final bool completed;
  final TextStyle? style;
  final VoidCallback? onTap;

  const DateLabel({
    super.key,
    required this.date,
    this.prefix = '',
    this.completed = false,
    this.style,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final local = date.toLocal();
    final now = DateTime.now();
    final day = DateTime(local.year, local.month, local.day);
    final today = DateTime(now.year, now.month, now.day);
    final isToday = day == today;
    final colors = context.slate;
    final color = completed
        ? colors['muted']
        : isToday
        ? colors['today']
        : day.isBefore(today)
        ? colors['overdue']
        : colors['muted'];
    final text = Text(
      '$prefix${isToday ? 'Today' : dateText(local)}',
      semanticsLabel: '$prefix${dateText(local)}',
      style: (style ?? const TextStyle()).copyWith(color: color),
    );
    return onTap == null ? text : InkWell(onTap: onTap, child: text);
  }
}
