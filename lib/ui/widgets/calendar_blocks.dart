import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/task.dart';
import '../../models/theme.dart';
import '../../state/workspace.dart';
import 'calendar_task_body.dart';
import 'command_input.dart';
import 'terminal_pane.dart';
import 'task_inline_editor.dart';
import 'labeled_icon_button.dart';
import 'calendar_period_view.dart';
import 'calendar_task_surface.dart';

const _hourHeight = 80.0;
const _minuteHeight = _hourHeight / 60;
const _gutter = 62.0;

class CalendarBlocks extends StatefulWidget {
  final WorkspaceController workspace;
  final Widget Function(Task) taskRow;
  final void Function(Task, String) action;
  final Future<void> Function(Task) toggleTimer;
  const CalendarBlocks({
    super.key,
    required this.workspace,
    required this.taskRow,
    required this.action,
    required this.toggleTimer,
  });

  @override
  State<CalendarBlocks> createState() => _CalendarBlocksState();
}

class _CalendarBlocksState extends State<CalendarBlocks> {
  DateTime day = DateTime.now();
  CalendarPeriod period = CalendarPeriod.day;
  bool overdueExpanded = false;

  void changePeriod(int offset) {
    final editing = widget.workspace.editingTaskId;
    if (editing != null) widget.workspace.endTaskEdit(editing);
    setState(() {
      day = switch (period) {
        CalendarPeriod.day => DateTime(day.year, day.month, day.day + offset),
        CalendarPeriod.week => DateTime(
          day.year,
          day.month,
          day.day + offset * 7,
        ),
        CalendarPeriod.month => DateTime(day.year, day.month + offset, 1),
      };
    });
  }

  void openDay(DateTime date) {
    setState(() {
      day = date;
      period = CalendarPeriod.day;
    });
  }

  String get periodTitle {
    if (period == CalendarPeriod.month) {
      return '${calendarMonths[day.month - 1]} ${day.year}';
    }
    if (period == CalendarPeriod.week) {
      final start = calendarWeekStart(day);
      final end = DateTime(start.year, start.month, start.day + 6);
      return '${dateText(start)} — ${dateText(end)}';
    }
    return dateText(day);
  }

  @override
  void didUpdateWidget(covariant CalendarBlocks oldWidget) {
    super.didUpdateWidget(oldWidget);
    final task = widget.workspace.tasks
        .where((t) => t.id == widget.workspace.editingTaskId)
        .firstOrNull;
    if (period == CalendarPeriod.day && task?.scheduled != null) {
      day = task!.scheduled!.toLocal();
    }
  }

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
    final dayTasks = tasks
        .where((t) => sameDay(t.scheduled!.toLocal(), day))
        .toList();
    final unscheduled = widget.workspace.tasks
        .where(
          (t) =>
              !t.done &&
              (t.scheduled == null ||
                  (t.allDay && sameDay(t.scheduled!.toLocal(), day))),
        )
        .toList();
    final dateToolbar = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 2,
      children: [
        LabeledIconButton(
          label: 'Previous ${period.name}',
          onPressed: () => changePeriod(-1),
          icon: const Icon(Icons.chevron_left),
        ),
        Text(periodTitle, textAlign: TextAlign.center),
        LabeledIconButton(
          label: 'Next ${period.name}',
          onPressed: () => changePeriod(1),
          icon: const Icon(Icons.chevron_right),
        ),
        TextButton(
          onPressed: () {
            final editing = widget.workspace.editingTaskId;
            if (editing != null) widget.workspace.endTaskEdit(editing);
            setState(() => day = today);
          },
          child: const Text('Today'),
        ),
        SegmentedButton<CalendarPeriod>(
          showSelectedIcon: false,
          style: const ButtonStyle(
            visualDensity: VisualDensity.compact,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          segments: const [
            ButtonSegment(value: CalendarPeriod.day, label: Text('Day')),
            ButtonSegment(value: CalendarPeriod.week, label: Text('Week')),
            ButtonSegment(value: CalendarPeriod.month, label: Text('Month')),
          ],
          selected: {period},
          onSelectionChanged: (selection) {
            final editing = widget.workspace.editingTaskId;
            if (editing != null) widget.workspace.endTaskEdit(editing);
            setState(() => period = selection.first);
          },
        ),
      ],
    );
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: TextButton(
                style: TextButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                ),
                onPressed: () =>
                    setState(() => overdueExpanded = !overdueExpanded),
                child: Row(
                  children: [
                    Icon(
                      overdueExpanded ? Icons.expand_less : Icons.expand_more,
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Text('OVERDUE · ${overdue.length}'),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (overdueExpanded && overdue.isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 150),
            child: SingleChildScrollView(
              child: Column(
                children: [for (final task in overdue) widget.taskRow(task)],
              ),
            ),
          ),
        const SizedBox(height: 6),
        TerminalPane(
          title: 'CALENDAR',
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: dateToolbar,
                ),
              ),
              if (unscheduled.isNotEmpty)
                _UnscheduledStrip(tasks: unscheduled, taskRow: widget.taskRow),
              if (period != CalendarPeriod.day)
                CalendarPeriodView(
                  day: day,
                  period: period,
                  tasks: tasks.toList(),
                  workspace: widget.workspace,
                  openDay: (date) => openDay(date),
                )
              else ...[
                _DayTimeline(
                  day: day,
                  tasks: dayTasks.where((t) => !t.allDay).toList(),
                  workspace: widget.workspace,
                  action: widget.action,
                  toggleTimer: widget.toggleTimer,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _UnscheduledStrip extends StatelessWidget {
  final List<Task> tasks;
  final Widget Function(Task) taskRow;

  const _UnscheduledStrip({required this.tasks, required this.taskRow});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 0, 0, 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Text(
            'ALL-DAY / UNSCHEDULED FOR DATE · ${tasks.length}',
            style: TextStyle(
              color: context.slate['muted'],
              fontSize: 10,
              letterSpacing: 0.6,
            ),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 150),
          child: SingleChildScrollView(
            child: Column(children: [for (final task in tasks) taskRow(task)]),
          ),
        ),
      ],
    ),
  );
}

class _DayTimeline extends StatefulWidget {
  final DateTime day;
  final List<Task> tasks;
  final WorkspaceController workspace;
  final void Function(Task, String) action;
  final Future<void> Function(Task) toggleTimer;
  const _DayTimeline({
    required this.day,
    required this.tasks,
    required this.workspace,
    required this.action,
    required this.toggleTimer,
  });

  @override
  State<_DayTimeline> createState() => _DayTimelineState();
}

class _DayTimelineState extends State<_DayTimeline> {
  final timelineKey = GlobalKey();
  final preview = ValueNotifier<({int minute, int duration})?>(null);
  final draftFocus = FocusNode();
  final timelineScroll = ScrollController();
  Timer? clockTimer;
  DateTime? draftTime;
  int? draftDuration;
  int? paintStart;
  int? paintingPointer;

  @override
  void initState() {
    super.initState();
    clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && sameDay(widget.day, DateTime.now())) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && timelineScroll.hasClients) {
        timelineScroll.jumpTo(7 * _hourHeight);
      }
    });
  }

  @override
  void didUpdateWidget(covariant _DayTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!sameDay(oldWidget.day, widget.day)) {
      draftTime = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && timelineScroll.hasClients) {
          timelineScroll.jumpTo(7 * _hourHeight);
        }
      });
    }
  }

  ({int minute, int duration})? dropPosition(DragTargetDetails<Task> details) {
    final box = timelineKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final local = box.globalToLocal(details.offset);
    final duration = (details.data.blockMinutes ?? details.data.minutes ?? 30)
        .clamp(1, 1440);
    final lastStart = ((1440 - duration) ~/ 15) * 15;
    final minute = ((local.dy / _minuteHeight / 15).round() * 15).clamp(
      0,
      lastStart,
    );
    return (minute: minute, duration: duration);
  }

  void move(DragTargetDetails<Task> details) {
    final position = dropPosition(details);
    if (position != preview.value) preview.value = position;
  }

  int minuteAt(Offset point) {
    final minute = (point.dy / _minuteHeight / 15).floor() * 15;
    return minute.clamp(0, 1425);
  }

  void createTask(TapUpDetails details) {
    final point = details.localPosition;
    if (point.dx < _gutter) return;
    final minute = minuteAt(point);
    final day = widget.day;
    setState(() {
      draftTime = DateTime(day.year, day.month, day.day, 0, minute);
      draftDuration = 30;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && draftTime != null) draftFocus.requestFocus();
    });
  }

  void startPaint(PointerDownEvent event) {
    if (event.localPosition.dx < _gutter) return;
    paintingPointer = event.pointer;
    paintStart = minuteAt(event.localPosition);
    preview.value = (minute: paintStart!, duration: 15);
  }

  void updatePaint(PointerMoveEvent event) {
    if (paintingPointer != event.pointer || paintStart == null) return;
    final box = timelineKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final local = box.globalToLocal(event.position);
    final current = minuteAt(local);
    final start = current < paintStart! ? current : paintStart!;
    final end = (current > paintStart! ? current : paintStart!) + 15;
    final clippedEnd = end.clamp(start + 15, 1440);
    preview.value = (minute: start, duration: clippedEnd - start);
  }

  void finishPaint(PointerEvent event) {
    if (paintingPointer != event.pointer) return;
    paintingPointer = null;
    final painted = preview.value;
    paintStart = null;
    preview.value = null;
    if (painted == null) return;
    final day = widget.day;
    setState(() {
      draftTime = DateTime(day.year, day.month, day.day, 0, painted.minute);
      draftDuration = painted.duration;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && draftTime != null) draftFocus.requestFocus();
    });
  }

  void closeDraft() {
    if (mounted) {
      setState(() {
        draftTime = null;
        draftDuration = null;
      });
    }
  }

  Future<void> accept(DragTargetDetails<Task> details) async {
    final position = dropPosition(details);
    preview.value = null;
    if (position == null) return;
    final day = widget.day;
    await widget.workspace.edit(details.data, {
      'scheduled': DateTime(
        day.year,
        day.month,
        day.day,
        0,
        position.minute,
      ).toIso8601String(),
      'allDay': false,
      'blockMinutes': position.duration,
    });
  }

  @override
  void dispose() {
    draftFocus.dispose();
    preview.dispose();
    timelineScroll.dispose();
    clockTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = (constraints.maxWidth - _gutter).clamp(
        0.0,
        double.infinity,
      );
      final editing = widget.tasks
          .where((t) => t.id == widget.workspace.editingTaskId)
          .firstOrNull;
      return DragTarget<Task>(
        onMove: move,
        onLeave: (_) => preview.value = null,
        onAcceptWithDetails: accept,
        builder: (context, candidates, rejected) => SizedBox(
          height: 620,
          child: Scrollbar(
            controller: timelineScroll,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: timelineScroll,
              child: SizedBox(
                key: timelineKey,
                height: _hourHeight * 24,
                child: Stack(
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onSecondaryTapUp: createTask,
                      child: Listener(
                        behavior: HitTestBehavior.opaque,
                        onPointerDown: startPaint,
                        onPointerMove: updatePaint,
                        onPointerUp: finishPaint,
                        onPointerCancel: (event) {
                          if (paintingPointer == event.pointer) {
                            paintingPointer = null;
                            paintStart = null;
                            preview.value = null;
                          }
                        },
                        child: const _TimeGrid(),
                      ),
                    ),
                    for (final block in _placeBlocks(widget.tasks))
                      _CalendarBlock(
                        key: ValueKey(block.task.id),
                        block: block,
                        left: _gutter + width * block.lane / block.lanes,
                        width: width / block.lanes,
                        workspace: widget.workspace,
                        action: widget.action,
                        toggleTimer: widget.toggleTimer,
                      ),
                    ValueListenableBuilder<({int minute, int duration})?>(
                      valueListenable: preview,
                      builder: (context, position, _) {
                        if (position == null) return const SizedBox.shrink();
                        return Positioned(
                          left: _gutter,
                          right: 0,
                          top: position.minute * _minuteHeight,
                          height: (position.duration * _minuteHeight).clamp(
                            1.0,
                            (_hourHeight * 24) -
                                position.minute * _minuteHeight,
                          ),
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: context.slate['accent'].withValues(
                                  alpha: 0.18,
                                ),
                                border: Border.all(
                                  color: context.slate['accent'],
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  '${position.duration}m',
                                  style: TextStyle(
                                    color: context.slate['accent'],
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    if (draftTime != null)
                      Positioned(
                        left: _gutter,
                        right: 0,
                        top:
                            (((draftTime!.hour * 60 + draftTime!.minute) *
                                    _minuteHeight)
                                .clamp(0.0, _hourHeight * 24 - 160)),
                        child: _CalendarDraft(
                          workspace: widget.workspace,
                          scheduled: draftTime!,
                          duration: draftDuration ?? 30,
                          focus: draftFocus,
                          close: closeDraft,
                        ),
                      ),
                    if (editing != null)
                      Positioned(
                        left: _gutter,
                        width: width.clamp(0.0, 420.0),
                        top:
                            (((editing.scheduled!.hour * 60 +
                                        editing.scheduled!.minute) *
                                    _minuteHeight)
                                .clamp(0.0, _hourHeight * 24 - 500)),
                        child: Material(
                          color: context.slate['surface'],
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 500),
                            child: SingleChildScrollView(
                              child: TaskInlineEditor(
                                key: ValueKey(editing.id),
                                task: editing,
                                workspace: widget.workspace,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (sameDay(widget.day, DateTime.now()))
                      Positioned(
                        left: _gutter,
                        right: 0,
                        top:
                            (DateTime.now().hour * 60 + DateTime.now().minute) *
                            _minuteHeight,
                        height: 2,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: context.slate['today'],
                              boxShadow: [
                                BoxShadow(
                                  color: context.slate['today'].withValues(
                                    alpha: 0.35,
                                  ),
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _CalendarDraft extends StatelessWidget {
  final WorkspaceController workspace;
  final DateTime scheduled;
  final int duration;
  final FocusNode focus;
  final VoidCallback close;
  const _CalendarDraft({
    required this.workspace,
    required this.scheduled,
    required this.duration,
    required this.focus,
    required this.close,
  });

  @override
  Widget build(BuildContext context) => Focus(
    onKeyEvent: (node, event) {
      if (event is KeyDownEvent &&
          event.logicalKey == LogicalKeyboardKey.escape) {
        close();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    },
    child: Material(
      color: context.slate['surface'],
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    "${scheduled.hour.toString().padLeft(2, '0')}:${scheduled.minute.toString().padLeft(2, '0')} · ${duration}m",
                    style: TextStyle(
                      color: context.slate['muted'],
                      fontSize: 11,
                    ),
                  ),
                ),
                LabeledIconButton(
                  label: 'Cancel task',
                  onPressed: close,
                  icon: const Icon(Icons.close, size: 16),
                ),
              ],
            ),
            CommandInput(
              workspace: workspace,
              scheduled: scheduled,
              scheduledAllDay: false,
              blockMinutes: duration,
              focusNode: focus,
              onAdded: close,
            ),
          ],
        ),
      ),
    ),
  );
}

class _TimeGrid extends StatelessWidget {
  const _TimeGrid();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var slot = 0; slot < 96; slot++) _TimeSlot(minute: slot * 15),
    ],
  );
}

class _TimeSlot extends StatelessWidget {
  final int minute;
  const _TimeSlot({required this.minute});

  @override
  Widget build(BuildContext context) {
    final colors = context.slate;
    final hourStart = minute % 60 == 0;
    return Container(
      height: _hourHeight / 4,
      decoration: BoxDecoration(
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
    final duration = (task.blockMinutes ?? task.minutes ?? 30).clamp(
      1,
      1440 - start,
    );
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
  final _PlacedBlock block;
  final double left, width;
  final WorkspaceController workspace;
  final void Function(Task, String) action;
  final Future<void> Function(Task) toggleTimer;

  const _CalendarBlock({
    super.key,
    required this.block,
    required this.left,
    required this.width,
    required this.workspace,
    required this.action,
    required this.toggleTimer,
  });

  @override
  State<_CalendarBlock> createState() => _CalendarBlockState();
}

class _CalendarBlockState extends State<_CalendarBlock> {
  double? dragStart, dragEnd;
  ({int start, int end})? pending;
  bool hovering = false, focused = false;

  Task get task => widget.block.task;
  int get duration => widget.block.end - widget.block.start;

  KeyEventResult handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key != LogicalKeyboardKey.arrowUp &&
        key != LogicalKeyboardKey.arrowDown) {
      return KeyEventResult.ignored;
    }
    final change = key == LogicalKeyboardKey.arrowUp ? -15 : 15;
    final start = task.scheduled!.toLocal();
    final oldStart = start.hour * 60 + start.minute;
    final oldDuration = task.blockMinutes ?? task.minutes ?? 15;
    if (HardwareKeyboard.instance.isShiftPressed) {
      final nextDuration = (oldDuration + change).clamp(15, 1440 - oldStart);
      if (nextDuration == oldDuration) return KeyEventResult.handled;
      widget.workspace.edit(task, {'blockMinutes': nextDuration});
    } else {
      final nextStart = (oldStart + change).clamp(0, 1440 - oldDuration);
      if (nextStart == oldStart) return KeyEventResult.handled;
      widget.workspace.edit(task, {
        'scheduled': DateTime(
          start.year,
          start.month,
          start.day,
          nextStart ~/ 60,
          nextStart % 60,
        ).toIso8601String(),
      });
    }
    return KeyEventResult.handled;
  }

  @override
  void didUpdateWidget(covariant _CalendarBlock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (pending != null &&
        widget.block.start == pending!.start &&
        widget.block.end == pending!.end) {
      pending = null;
      dragStart = null;
      dragEnd = null;
    }
  }

  void resize(DragUpdateDetails details, {required bool fromTop}) {
    if (pending != null) return;
    final delta = details.delta.dy / _minuteHeight;
    final minimum = duration.clamp(1, 15).toDouble();
    setState(() {
      dragStart ??= widget.block.start.toDouble();
      dragEnd ??= widget.block.end.toDouble();
      if (fromTop) {
        dragStart = (dragStart! + delta).clamp(0.0, dragEnd! - minimum);
      } else {
        dragEnd = (dragEnd! + delta).clamp(dragStart! + minimum, 1440.0);
      }
    });
  }

  Future<void> finishResize({required bool fromTop}) async {
    if (dragStart == null || dragEnd == null || pending != null) return;
    final minimum = duration.clamp(1, 15);
    final start = fromTop
        ? ((dragStart! / 15).round() * 15).clamp(0, widget.block.end - minimum)
        : widget.block.start;
    final end = fromTop
        ? widget.block.end
        : ((dragEnd! / 15).round() * 15).clamp(start + minimum, 1440);
    if (start == widget.block.start && end == widget.block.end) {
      cancelResize();
      return;
    }
    setState(() {
      pending = (start: start, end: end);
      dragStart = start.toDouble();
      dragEnd = end.toDouble();
    });
    final scheduled = task.scheduled!;
    try {
      await widget.workspace.edit(task, {
        if (start != widget.block.start)
          'scheduled': scheduled
              .copyWith(
                hour: start ~/ 60,
                minute: start % 60,
                second: 0,
                millisecond: 0,
                microsecond: 0,
              )
              .toIso8601String(),
        'blockMinutes': end - start,
      });
    } catch (error, stack) {
      if (mounted) {
        setState(() {
          pending = null;
          dragStart = null;
          dragEnd = null;
        });
      }
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
    }
  }

  void cancelResize() {
    if (pending != null) return;
    setState(() {
      dragStart = null;
      dragEnd = null;
    });
  }

  Widget resizeEdge({required bool fromTop, required double extent}) =>
      MouseRegion(
        cursor: SystemMouseCursors.resizeUpDown,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragUpdate: (details) => resize(details, fromTop: fromTop),
          onVerticalDragEnd: (_) => finishResize(fromTop: fromTop),
          onVerticalDragCancel: cancelResize,
          child: SizedBox(height: extent, width: double.infinity),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final accent = calendarTaskColor(context, widget.workspace, task);
    final start = dragStart ?? widget.block.start.toDouble();
    final end = dragEnd ?? widget.block.end.toDouble();
    final top = (start * _minuteHeight).clamp(0.0, _hourHeight * 24 - 16);
    final height = ((end - start) * _minuteHeight).clamp(
      16.0,
      _hourHeight * 24 - top,
    );
    final edgeExtent = height < 40 ? 4.0 : 7.0;
    return Positioned(
      left: widget.left,
      width: widget.width,
      top: top,
      height: height,
      child: Focus(
        onFocusChange: (value) => setState(() => focused = value),
        onKeyEvent: handleKey,
        child: MouseRegion(
          onEnter: (_) {
            setState(() => hovering = true);
            widget.workspace.hoveredTaskId = task.id;
          },
          onExit: (_) {
            setState(() => hovering = false);
            if (widget.workspace.hoveredTaskId == task.id) {
              widget.workspace.hoveredTaskId = null;
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: CalendarTaskSurface(
              color: accent,
              padding: EdgeInsets.zero,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        5,
                        edgeExtent,
                        2,
                        edgeExtent,
                      ),
                      child: CalendarTaskBody(
                        task: task,
                        workspace: widget.workspace,
                        height: height,
                        action: widget.action,
                        showActions: hovering || focused,
                        onToggleTimer: () {
                          widget.toggleTimer(task);
                        },
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: resizeEdge(fromTop: true, extent: edgeExtent),
                  ),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: resizeEdge(fromTop: false, extent: edgeExtent),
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
