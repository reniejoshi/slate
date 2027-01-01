import 'package:flutter/material.dart';

import '../../models/task.dart';
import '../../models/theme.dart';
import '../../state/workspace.dart';
import 'markdown_title.dart';
import 'terminal_pane.dart';

const _hourHeight = 80.0;
const _minuteHeight = _hourHeight / 60;
const _gutter = 62.0;

class CalendarBlocks extends StatefulWidget {
  final WorkspaceController workspace;
  final Widget Function(Task) taskRow;
  final void Function(Task, String) action;
  const CalendarBlocks({
    super.key,
    required this.workspace,
    required this.taskRow,
    required this.action,
  });

  @override
  State<CalendarBlocks> createState() => _CalendarBlocksState();
}

class _CalendarBlocksState extends State<CalendarBlocks> {
  DateTime day = DateTime.now();

  void changeDay(int offset) => setState(() {
    day = DateTime(day.year, day.month, day.day + offset);
  });

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final midnight = DateTime(today.year, today.month, today.day);
    final tasks = widget.workspace.tasks.where(
      (t) => !t.done && t.scheduled != null,
    );
    final overdue = tasks
        .where((t) => t.scheduled!.isBefore(midnight))
        .toList();
    final dayTasks = tasks.where((t) => sameDay(t.scheduled!, day)).toList();
    return Column(
      children: [
        TerminalPane(
          title: 'OVERDUE',
          child: Column(
            children: [
              if (overdue.isEmpty)
                Text(
                  'No overdue tasks',
                  style: TextStyle(color: context.slate['muted']),
                ),
              for (final task in overdue) widget.taskRow(task),
            ],
          ),
        ),
        const SizedBox(height: 16),
        TerminalPane(
          title: 'CALENDAR',
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => changeDay(-1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(dateText(day), textAlign: TextAlign.center),
                  ),
                  IconButton(
                    onPressed: () => changeDay(1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              for (final task in dayTasks.where((t) => t.allDay))
                widget.taskRow(task),
              _DayTimeline(
                day: day,
                tasks: dayTasks.where((t) => !t.allDay).toList(),
                workspace: widget.workspace,
                action: widget.action,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DayTimeline extends StatelessWidget {
  final DateTime day;
  final List<Task> tasks;
  final WorkspaceController workspace;
  final void Function(Task, String) action;
  const _DayTimeline({
    required this.day,
    required this.tasks,
    required this.workspace,
    required this.action,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = (constraints.maxWidth - _gutter).clamp(
        0.0,
        double.infinity,
      );
      return SizedBox(
        height: _hourHeight * 24,
        child: Stack(
          children: [
            Column(
              children: [
                for (var slot = 0; slot < 96; slot++)
                  _TimeSlot(day: day, minute: slot * 15, workspace: workspace),
              ],
            ),
            for (final block in _placeBlocks(tasks))
              Positioned(
                left: _gutter + width * block.lane / block.lanes,
                width: width / block.lanes,
                top: (block.start * _minuteHeight).clamp(
                  0.0,
                  _hourHeight * 24 - 16,
                ),
                height: ((block.end - block.start) * _minuteHeight).clamp(
                  16.0,
                  _hourHeight * 24,
                ),
                child: MouseRegion(
                  onEnter: (_) => workspace.hoveredTaskId = block.task.id,
                  onExit: (_) {
                    if (workspace.hoveredTaskId == block.task.id) {
                      workspace.hoveredTaskId = null;
                    }
                  },
                  child: _CalendarBlock(
                    key: ValueKey(block.task.id),
                    task: block.task,
                    workspace: workspace,
                    action: action,
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _TimeSlot extends StatelessWidget {
  final DateTime day;
  final int minute;
  final WorkspaceController workspace;
  const _TimeSlot({
    required this.day,
    required this.minute,
    required this.workspace,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.slate;
    final hourStart = minute % 60 == 0;
    return DragTarget<Task>(
      onAcceptWithDetails: (details) => workspace.edit(details.data, {
        'scheduled': DateTime(
          day.year,
          day.month,
          day.day,
          0,
          minute,
        ).toIso8601String(),
        'allDay': false,
      }),
      builder: (context, candidates, rejected) => Container(
        height: _hourHeight / 4,
        decoration: BoxDecoration(
          color: candidates.isEmpty ? null : colors['highlight'],
          border: Border(
            top: BorderSide(
              color: hourStart
                  ? colors['border']
                  : colors['border'].withValues(alpha: 0.35),
            ),
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: _gutter,
              child: hourStart
                  ? Text(
                      "${(minute ~/ 60).toString().padLeft(2, '0')}:00",
                      style: TextStyle(color: colors['muted'], fontSize: 11),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _PlacedBlock {
  final Task task;
  final int start, end, lane;
  int lanes = 1;
  _PlacedBlock(this.task, this.start, this.end, this.lane);
}

List<_PlacedBlock> _placeBlocks(List<Task> tasks) {
  final ordered = List<Task>.of(tasks)
    ..sort((a, b) => a.scheduled!.compareTo(b.scheduled!));
  final result = <_PlacedBlock>[];
  final group = <_PlacedBlock>[];
  final laneEnds = <int>[];
  var groupEnd = 0;

  void finishGroup() {
    for (final block in group) {
      block.lanes = laneEnds.length;
    }
    group.clear();
    laneEnds.clear();
  }

  for (final task in ordered) {
    final start = task.scheduled!.hour * 60 + task.scheduled!.minute;
    final duration = (task.blockMinutes ?? task.minutes).clamp(1, 1440 - start);
    final end = start + duration;
    if (group.isNotEmpty && start >= groupEnd) finishGroup();
    var lane = laneEnds.indexWhere((end) => end <= start);
    if (lane < 0) {
      lane = laneEnds.length;
      laneEnds.add(end);
    } else {
      laneEnds[lane] = end;
    }
    final block = _PlacedBlock(task, start, end, lane);
    result.add(block);
    group.add(block);
    groupEnd = group.isEmpty || group.length == 1 || end > groupEnd
        ? end
        : groupEnd;
  }
  finishGroup();
  return result;
}

class _CalendarBlock extends StatefulWidget {
  final Task task;
  final WorkspaceController workspace;
  final void Function(Task, String) action;
  const _CalendarBlock({
    super.key,
    required this.task,
    required this.workspace,
    required this.action,
  });

  @override
  State<_CalendarBlock> createState() => _CalendarBlockState();
}

class _CalendarBlockState extends State<_CalendarBlock> {
  double? dragMinutes;

  void resize(DragUpdateDetails details) => setState(() {
    final task = widget.task;
    final start = task.scheduled!.hour * 60 + task.scheduled!.minute;
    dragMinutes =
        ((dragMinutes ?? (task.blockMinutes ?? task.minutes).toDouble()) +
                details.delta.dy / _minuteHeight)
            .clamp(
              (1440 - start).clamp(1, 15).toDouble(),
              (1440 - start).toDouble(),
            );
  });

  Future<void> finishResize() async {
    final minutes = dragMinutes;
    if (minutes == null) return;
    final task = widget.task;
    final remaining = 1440 - task.scheduled!.hour * 60 - task.scheduled!.minute;
    final snapped = ((minutes / 15).round() * 15).clamp(1, remaining);
    setState(() => dragMinutes = null);
    await widget.workspace.edit(task, {'blockMinutes': snapped});
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.slate;
    final priority = widget.workspace.priority(widget.task.priorityId);
    final accent = priority == null ? colors['accent'] : Color(priority.color);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: LayoutBuilder(
        builder: (context, bounds) {
          final start = widget.task.scheduled!;
          final maxHeight =
              (1440 - start.hour * 60 - start.minute) * _minuteHeight;
          final height = dragMinutes == null
              ? bounds.maxHeight
              : (dragMinutes! * _minuteHeight).clamp(1.0, maxHeight);
          return OverflowBox(
            alignment: Alignment.topCenter,
            minHeight: height,
            maxHeight: height,
            child: Container(
              decoration: BoxDecoration(
                color: colors['highlight'],
                border: Border.all(color: accent),
              ),
              child: Column(
                children: [
                  Expanded(
                    child: Draggable<Task>(
                      data: widget.task,
                      feedback: Material(
                        color: colors['surface'],
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(widget.task.title),
                        ),
                      ),
                      child: GestureDetector(
                        onDoubleTap: () => widget.action(widget.task, 'edit'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: ClipRect(
                              child: MarkdownTitle(
                                widget.task.title,
                                style: TextStyle(
                                  color: colors['text'],
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  MouseRegion(
                    cursor: SystemMouseCursors.resizeUpDown,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onVerticalDragUpdate: resize,
                      onVerticalDragEnd: (_) => finishResize(),
                      onVerticalDragCancel: () =>
                          setState(() => dragMinutes = null),
                      child: SizedBox(
                        height: 7,
                        child: Center(
                          child: Container(width: 24, height: 2, color: accent),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
