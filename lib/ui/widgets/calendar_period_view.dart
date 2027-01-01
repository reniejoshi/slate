import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/task.dart';
import '../../models/theme.dart';
import '../../state/workspace.dart';
import 'calendar_task_surface.dart';

enum CalendarPeriod { day, week, month }

const calendarMonths = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _hourHeight = 52.0;
const _gutter = 52.0;

DateTime calendarWeekStart(DateTime date) =>
    DateTime(date.year, date.month, date.day - date.weekday + 1);

DateTime _addDays(DateTime day, int count) =>
    DateTime(day.year, day.month, day.day + count);

class CalendarPeriodView extends StatelessWidget {
  final DateTime day;
  final CalendarPeriod period;
  final List<Task> tasks;
  final WorkspaceController workspace;
  final ValueChanged<DateTime> openDay;
  final ValueChanged<Task> editTask;

  const CalendarPeriodView({
    super.key,
    required this.day,
    required this.period,
    required this.tasks,
    required this.workspace,
    required this.openDay,
    required this.editTask,
  });

  Future<void> moveTask(
    Task task,
    DateTime day, {
    int? minute,
    bool? allDay,
  }) async {
    final latest = workspace.tasks.where((t) => t.id == task.id).firstOrNull;
    if (latest == null || latest.done) return;
    final original = latest.scheduled?.toLocal();
    final isAllDay = allDay ?? latest.allDay;
    final start =
        minute ??
        (isAllDay ? 0 : (original?.hour ?? 0) * 60 + (original?.minute ?? 0));
    final scheduled = DateTime(
      day.year,
      day.month,
      day.day,
      start ~/ 60,
      start % 60,
    );
    if (original == scheduled && latest.allDay == isAllDay) return;
    await workspace.edit(latest, {
      'scheduled': scheduled.toIso8601String(),
      'allDay': isAllDay,
    });
  }

  @override
  Widget build(BuildContext context) {
    final first = period == CalendarPeriod.month
        ? calendarWeekStart(DateTime(day.year, day.month))
        : calendarWeekStart(day);
    final days = [
      for (var i = 0; i < (period == CalendarPeriod.month ? 42 : 7); i++)
        _addDays(first, i),
    ];
    final byDay = <String, List<Task>>{};
    for (final task in tasks) {
      if (task.scheduled == null) continue;
      byDay
          .putIfAbsent(dateText(task.scheduled!.toLocal()), () => [])
          .add(task);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final minWidth = period == CalendarPeriod.week ? 900.0 : 700.0;
        final width = math.max(constraints.maxWidth, minWidth);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: period == CalendarPeriod.month
                ? _MonthGrid(
                    days: days,
                    tasks: byDay,
                    month: day.month,
                    workspace: workspace,
                    openDay: openDay,
                    editTask: editTask,
                    moveTask: (task, day) => moveTask(task, day),
                  )
                : _WeekGrid(
                    days: days,
                    tasks: byDay,
                    workspace: workspace,
                    openDay: openDay,
                    editTask: editTask,
                    moveTask: (task, day, minute, allDay) =>
                        moveTask(task, day, minute: minute, allDay: allDay),
                  ),
          ),
        );
      },
    );
  }
}

class _MonthGrid extends StatelessWidget {
  final List<DateTime> days;
  final Map<String, List<Task>> tasks;
  final int month;
  final WorkspaceController workspace;
  final ValueChanged<DateTime> openDay;
  final ValueChanged<Task> editTask;
  final Future<void> Function(Task, DateTime) moveTask;

  const _MonthGrid({
    required this.days,
    required this.tasks,
    required this.month,
    required this.workspace,
    required this.openDay,
    required this.editTask,
    required this.moveTask,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          for (final name in _weekdays)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  name,
                  style: TextStyle(color: context.slate['muted']),
                ),
              ),
            ),
        ],
      ),
      for (var week = 0; week < 6; week++)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final day in days.skip(week * 7).take(7))
              Expanded(
                child: DragTarget<Task>(
                  onAcceptWithDetails: (details) => moveTask(details.data, day),
                  builder: (context, candidates, _) => Container(
                    height: 140,
                    decoration: BoxDecoration(
                      color: candidates.isNotEmpty
                          ? context.slate['highlight']
                          : day.month == month
                          ? context.slate['surface']
                          : context.slate['canvas'],
                      border: Border.all(
                        color: context.slate['border'],
                        width: 0.5,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        InkWell(
                          onTap: () => openDay(day),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            child: Text(
                              day.day.toString(),
                              style: TextStyle(
                                color: sameDay(day, DateTime.now())
                                    ? context.slate['today']
                                    : context.slate['muted'],
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final task
                                    in tasks[dateText(day)] ?? const <Task>[])
                                  _TaskChip(
                                    task: task,
                                    workspace: workspace,
                                    onTap: () => editTask(task),
                                    compact: true,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
    ],
  );
}

class _WeekGrid extends StatelessWidget {
  final List<DateTime> days;
  final Map<String, List<Task>> tasks;
  final WorkspaceController workspace;
  final ValueChanged<DateTime> openDay;
  final ValueChanged<Task> editTask;
  final Future<void> Function(Task, DateTime, int?, bool?) moveTask;

  const _WeekGrid({
    required this.days,
    required this.tasks,
    required this.workspace,
    required this.openDay,
    required this.editTask,
    required this.moveTask,
  });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: _gutter,
            height: 76,
            child: Text(
              'All day',
              style: TextStyle(color: context.slate['muted'], fontSize: 10),
            ),
          ),
          for (final day in days)
            Expanded(
              child: DragTarget<Task>(
                onAcceptWithDetails: (d) => moveTask(d.data, day, null, true),
                builder: (context, candidates, _) => Container(
                  height: 76,
                  decoration: BoxDecoration(
                    color: candidates.isEmpty
                        ? context.slate['surface']
                        : context.slate['highlight'],
                    border: Border.all(
                      color: context.slate['border'],
                      width: 0.5,
                    ),
                  ),
                  child: Column(
                    children: [
                      InkWell(
                        onTap: () => openDay(day),
                        child: Padding(
                          padding: const EdgeInsets.all(5),
                          child: Text(
                            _weekdays[day.weekday - 1] +
                                ' ' +
                                day.day.toString(),
                            style: TextStyle(
                              color: sameDay(day, DateTime.now())
                                  ? context.slate['today']
                                  : context.slate['text'],
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          child: Column(
                            children: [
                              for (final task
                                  in (tasks[dateText(day)] ?? const <Task>[])
                                      .where((t) => t.allDay))
                                _TaskChip(
                                  task: task,
                                  workspace: workspace,
                                  onTap: () => editTask(task),
                                  compact: true,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: _gutter,
            child: Column(
              children: [
                for (var hour = 0; hour < 24; hour++)
                  SizedBox(
                    height: _hourHeight,
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: Text(
                        hour.toString().padLeft(2, '0') + ':00',
                        style: TextStyle(
                          color: context.slate['muted'],
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          for (final day in days)
            Expanded(
              child: _WeekDay(
                day: day,
                tasks: (tasks[dateText(day)] ?? const <Task>[])
                    .where((t) => !t.allDay)
                    .toList(),
                workspace: workspace,
                editTask: editTask,
                moveTask: (task, minute) => moveTask(task, day, minute, false),
              ),
            ),
        ],
      ),
    ],
  );
}

class _WeekDay extends StatefulWidget {
  final DateTime day;
  final List<Task> tasks;
  final WorkspaceController workspace;
  final ValueChanged<Task> editTask;
  final Future<void> Function(Task, int) moveTask;

  const _WeekDay({
    required this.day,
    required this.tasks,
    required this.workspace,
    required this.editTask,
    required this.moveTask,
  });

  @override
  State<_WeekDay> createState() => _WeekDayState();
}

class _WeekDayState extends State<_WeekDay> {
  final gridKey = GlobalKey();
  int? preview;

  int minuteAt(Offset offset) {
    final box = gridKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return 0;
    final y = box.globalToLocal(offset).dy;
    return ((y / _hourHeight * 60 / 15).round() * 15).clamp(0, 1425);
  }

  @override
  Widget build(BuildContext context) => DragTarget<Task>(
    onMove: (d) {
      final minute = minuteAt(d.offset);
      if (minute != preview) setState(() => preview = minute);
    },
    onLeave: (_) => setState(() => preview = null),
    onAcceptWithDetails: (d) async {
      final minute = minuteAt(d.offset);
      setState(() => preview = null);
      await widget.moveTask(d.data, minute);
    },
    builder: (context, candidates, _) => SizedBox(
      key: gridKey,
      height: _hourHeight * 24,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            children: [
              for (var hour = 0; hour < 24; hour++)
                Positioned(
                  top: hour * _hourHeight,
                  left: 0,
                  right: 0,
                  height: _hourHeight,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(color: context.slate['border']),
                        left: BorderSide(color: context.slate['border']),
                        right: BorderSide(color: context.slate['border']),
                      ),
                    ),
                  ),
                ),
              for (final event in _weekEvents(widget.tasks))
                _WeekResizableBlock(
                  key: ValueKey(event.task.id),
                  event: event,
                  workspace: widget.workspace,
                  onTap: () => widget.editTask(event.task),
                  left: constraints.maxWidth * event.lane / event.lanes + 2,
                  width: math.max(1, constraints.maxWidth / event.lanes - 4),
                ),
              if (preview != null)
                Positioned(
                  top: preview! / 60 * _hourHeight,
                  left: 1,
                  right: 1,
                  height: 18,
                  child: IgnorePointer(
                    child: ColoredBox(
                      color: context.slate['accent'].withValues(alpha: 0.4),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

class _WeekResizableBlock extends StatefulWidget {
  final _WeekEvent event;
  final WorkspaceController workspace;
  final VoidCallback onTap;
  final double left, width;

  const _WeekResizableBlock({
    super.key,
    required this.event,
    required this.workspace,
    required this.onTap,
    required this.left,
    required this.width,
  });

  @override
  State<_WeekResizableBlock> createState() => _WeekResizableBlockState();
}

class _WeekResizableBlockState extends State<_WeekResizableBlock> {
  double? start, end;
  bool hovering = false;
  ({int start, int end})? pending;

  @override
  void didUpdateWidget(covariant _WeekResizableBlock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (pending != null &&
        widget.event.start == pending!.start &&
        widget.event.end == pending!.end) {
      pending = null;
      start = null;
      end = null;
    }
  }

  void resize(DragUpdateDetails details, {required bool fromTop}) {
    if (pending != null) return;
    final delta = details.delta.dy / _hourHeight * 60;
    final minimum = (widget.event.end - widget.event.start).clamp(1, 15);
    setState(() {
      start ??= widget.event.start.toDouble();
      end ??= widget.event.end.toDouble();
      if (fromTop) {
        start = (start! + delta).clamp(0.0, end! - minimum);
      } else {
        end = (end! + delta).clamp(start! + minimum, 1440.0);
      }
    });
  }

  void cancel() {
    if (pending != null || start == null) return;
    setState(() {
      start = null;
      end = null;
    });
  }

  Future<void> finish({required bool fromTop}) async {
    if (start == null || end == null || pending != null) return;
    final event = widget.event;
    final minimum = (event.end - event.start).clamp(1, 15);
    final newStart = fromTop
        ? ((start! / 15).round() * 15).clamp(0, event.end - minimum)
        : event.start;
    final newEnd = fromTop
        ? event.end
        : ((end! / 15).round() * 15).clamp(newStart + minimum, 1440);
    if (newStart == event.start && newEnd == event.end) {
      cancel();
      return;
    }
    setState(() {
      pending = (start: newStart, end: newEnd);
      start = newStart.toDouble();
      end = newEnd.toDouble();
    });
    final latest = widget.workspace.tasks
        .where((task) => task.id == event.task.id)
        .firstOrNull;
    if (latest?.scheduled == null) {
      reset();
      return;
    }
    final scheduled = latest!.scheduled!.toLocal();
    try {
      await widget.workspace.edit(latest, {
        if (newStart != event.start)
          'scheduled': DateTime(
            scheduled.year,
            scheduled.month,
            scheduled.day,
            newStart ~/ 60,
            newStart % 60,
          ).toIso8601String(),
        'blockMinutes': newEnd - newStart,
      });
    } catch (error, stack) {
      reset();
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
    }
  }

  void reset() {
    if (!mounted) return;
    setState(() {
      pending = null;
      start = null;
      end = null;
    });
  }

  Widget handle({required bool fromTop, required double height}) => MouseRegion(
    cursor: SystemMouseCursors.resizeUpDown,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: (details) => resize(details, fromTop: fromTop),
      onVerticalDragEnd: (_) => finish(fromTop: fromTop),
      onVerticalDragCancel: cancel,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: (hovering || start != null)
            ? Center(
                child: Container(
                  width: 14,
                  height: 2,
                  decoration: BoxDecoration(
                    color: calendarTaskColor(
                      context,
                      widget.workspace,
                      widget.event.task,
                    ),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              )
            : null,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final first = start ?? widget.event.start.toDouble();
    final last = end ?? widget.event.end.toDouble();
    final top = (first / 60 * _hourHeight).clamp(0.0, _hourHeight * 24 - 18);
    final height = math.max(18.0, (last - first) / 60 * _hourHeight - 1);
    final edge = height < 40 ? 4.0 : 7.0;
    return Positioned(
      left: widget.left,
      width: widget.width,
      top: top,
      height: math.min(height, _hourHeight * 24 - top),
      child: MouseRegion(
        onEnter: (_) => setState(() => hovering = true),
        onExit: (_) => setState(() => hovering = false),
        child: Stack(
          children: [
            Positioned.fill(
              child: _TaskChip(
                task: widget.event.task,
                workspace: widget.workspace,
                onTap: widget.onTap,
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: handle(fromTop: true, height: edge),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: handle(fromTop: false, height: edge),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekEvent {
  final Task task;
  final int start, end, lane;
  int lanes = 1;
  _WeekEvent(this.task, this.start, this.end, this.lane);
}

List<_WeekEvent> _weekEvents(List<Task> tasks) {
  final sorted = List<Task>.of(tasks)
    ..sort((a, b) => a.scheduled!.compareTo(b.scheduled!));
  final result = <_WeekEvent>[];
  final group = <_WeekEvent>[];
  final laneEnds = <int>[];
  var groupEnd = 0;
  void finish() {
    for (final event in group) {
      event.lanes = laneEnds.length;
    }
    group.clear();
    laneEnds.clear();
  }

  for (final task in sorted) {
    final date = task.scheduled!.toLocal();
    final start = date.hour * 60 + date.minute;
    final end = math
        .min(1440, start + math.max(1, task.blockMinutes ?? task.minutes ?? 1))
        .toInt();
    if (group.isNotEmpty && start >= groupEnd) finish();
    var lane = laneEnds.indexWhere((end) => end <= start);
    if (lane < 0) {
      lane = laneEnds.length;
      laneEnds.add(end);
    } else {
      laneEnds[lane] = end;
    }
    final event = _WeekEvent(task, start, end, lane);
    result.add(event);
    group.add(event);
    groupEnd = math.max(group.length == 1 ? end : groupEnd, end);
  }
  finish();
  return result;
}

class _TaskChip extends StatelessWidget {
  final Task task;
  final WorkspaceController workspace;
  final VoidCallback onTap;
  final bool compact;

  const _TaskChip({
    required this.task,
    required this.workspace,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = calendarTaskColor(context, workspace, task);
    final time = task.scheduled?.toLocal();
    final prefix = task.allDay || time == null
        ? ''
        : time.hour.toString().padLeft(2, '0') +
              ':' +
              time.minute.toString().padLeft(2, '0') +
              ' ';
    return Draggable<Task>(
      data: task,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Material(
        color: context.slate['surface'],
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Text(task.title),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
          child: CalendarTaskSurface(
            color: color,
            padding: EdgeInsets.fromLTRB(
              8,
              compact ? 3 : 2,
              4,
              compact ? 3 : 2,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) =>
                  compact || constraints.maxHeight < 30
                  ? Text(
                      prefix + task.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.slate['text'],
                        fontSize: 11,
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          task.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.slate['text'],
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          calendarTaskTime(task),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.slate['muted'],
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
