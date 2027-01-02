import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/setting_parts.dart';
import 'task_log.dart';

/// Gelb für „pausiert“: die Aufgabe wartet und macht von selbst weiter
const _paused = Color(0xFFC98A1A);

/// Wie eine Aufgabe gerade dasteht; daraus folgen Ring, Text und Knopf
enum TaskState { running, paused, done, failed, never }

/// Zustand, Prozent (0–1, `null` unbekannt) und die zwei Zeilen unter dem Namen
typedef TaskView = ({TaskState state, double? share, String line, String? sub});

TaskView taskView(BuildContext context, Json task) {
  final l = context.l;
  final (done, total, skipped) = (
    task['done'] as int? ?? 0,
    task['total'] as int? ?? 0,
    task['skipped'] as int? ?? 0,
  );
  final share = total > 0 ? (done / total).clamp(0.0, 1.0) : null;
  final error = task['error'] as String?;
  final finished = task['finished'] as int?;
  final when = finished == null ? null : shortWhen(context, finished);
  if (task['running'] == true) {
    final current = task['current'] as String?;
    // Die Quelle weist ab: Der Lauf wartet und macht zur genannten Zeit weiter
    if (task['waiting'] case final int until) {
      return (
        state: TaskState.paused,
        share: share,
        line: l.taskWaiting(
          sourceName(task['waiting_for'] as String? ?? ''),
          shortWhen(context, until, timeOnly: true),
        ),
        sub: l.taskProgress(done, total),
      );
    }
    return (
      state: TaskState.running,
      share: share,
      line: l.taskRunning(done, total),
      sub: [
        if (current != null) l.taskCurrent(current),
        if (skipped > 0) l.taskSkipped(skipped),
      ].join(' · ').nonEmpty,
    );
  }
  // Am Tageslimit pausiert die Aufgabe nur; nachts geht es weiter
  if (error == 'omdb_limit') {
    return (
      state: TaskState.paused,
      share: share,
      line: l.taskRatingsPaused(done, total),
      sub: when,
    );
  }
  if (error != null) {
    return (
      state: TaskState.failed,
      share: share,
      line: errorText(context, ApiException(error)),
      sub: when,
    );
  }
  if (finished == null) {
    return (state: TaskState.never, share: null, line: l.taskNever, sub: null);
  }
  return (
    state: TaskState.done,
    share: 1,
    line: l.taskDone(done, skipped),
    sub: when,
  );
}

extension on String {
  String? get nonEmpty => isEmpty ? null : this;
}

/// Ring wie beim Herunterladen: grün mit Prozent, solange es läuft; gelb, solange es
/// pausiert; grün gefüllt mit Haken, wenn fertig; rot bei einem Abbruch; leer, wenn nie
class TaskRing extends StatelessWidget {
  const TaskRing(this.state, this.share, {super.key, this.size = 56});

  final TaskState state;
  final double? share;
  final double size;

  @override
  Widget build(BuildContext context) {
    final skin = context.skin;
    Widget filled(Color color, IconData icon) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Icon(icon, color: Colors.white, size: size * .5),
    );
    switch (state) {
      case TaskState.done:
        return filled(Skin.success, Icons.check_rounded);
      case TaskState.failed:
        return filled(Skin.danger, Icons.priority_high_rounded);
      case TaskState.running || TaskState.paused || TaskState.never:
        final color = state == TaskState.paused ? _paused : Skin.success;
        final share = this.share;
        return SizedBox.square(
          dimension: size,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CircularProgressIndicator(
                value: state == TaskState.never ? 0 : share,
                strokeWidth: 5,
                strokeCap: StrokeCap.round,
                color: color,
                backgroundColor: skin.text.withValues(alpha: .12),
              ),
              if (state != TaskState.never && share != null)
                Center(
                  child: Text(
                    '${(share * 100).floor()}\u202f%',
                    style: TextStyle(
                      fontSize: size >= 52 ? 13 : 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
        );
    }
  }
}

/// Kleines farbiges Schild: „Läuft“, „Pausiert“ oder die Zahlen über der Liste
class TaskChip extends StatelessWidget {
  const TaskChip(this.text, this.color, {super.key});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 12,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

/// Über der Liste: wie viele laufen, pausieren, abbrachen (nur, was es gibt)
class TaskSummary extends StatelessWidget {
  const TaskSummary(this.views, {super.key});

  final List<TaskView> views;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    int count(TaskState s) => views.where((v) => v.state == s).length;
    final chips = [
      if (count(TaskState.running) case final n when n > 0)
        TaskChip(l.tasksRunningCount(n), Skin.success),
      if (count(TaskState.paused) case final n when n > 0)
        TaskChip(l.tasksPausedCount(n), _paused),
      if (count(TaskState.failed) case final n when n > 0)
        TaskChip(l.tasksFailedCount(n), Skin.danger),
    ];
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Wrap(spacing: 8, runSpacing: 8, children: chips),
    );
  }
}

/// Eine Aufgabe: Ring, Name mit Erklärung, Stand, Zeit und rechts Knopf oder Schild
class TaskRow extends StatefulWidget {
  const TaskRow({
    super.key,
    required this.name,
    required this.info,
    required this.view,
    required this.onRun,
    this.onCancel,
    this.stopping = false,
    this.last = false,
  });

  final String name;
  final String info;
  final TaskView view;

  /// `null`: kein Knopf (läuft nur über die eigene Seite)
  final VoidCallback? onRun;

  /// Läuft und lässt sich abbrechen: Knopf links neben dem Schild
  final VoidCallback? onCancel;

  /// Abbrechen ist angefordert; die Aufgabe hört nach dem aktuellen Schritt auf
  final bool stopping;
  final bool last;

  @override
  State<TaskRow> createState() => _TaskRowState();
}

class _TaskRowState extends State<TaskRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final view = widget.view;
    final phone = MediaQuery.sizeOf(context).width < 600;
    final lineColor = switch (view.state) {
      TaskState.paused => _paused,
      TaskState.failed => Skin.danger,
      _ => skin.text,
    };
    final onRun = widget.onRun;
    final onCancel = widget.onCancel;
    // Läuft die Aufgabe: links „Abbrechen“, rechts das Schild
    Widget withCancel(Widget chip) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.stopping)
          Text(
            l.taskStopping,
            style: TextStyle(fontSize: 13, color: skin.muted),
          )
        else if (onCancel != null)
          OutlinedButton(onPressed: onCancel, child: Text(l.taskCancel)),
        const SizedBox(width: 10),
        chip,
      ],
    );
    final Widget control = switch (view.state) {
      TaskState.running => withCancel(
        TaskChip(l.taskRunningBadge, Skin.success),
      ),
      TaskState.paused => withCancel(TaskChip(l.taskPausedBadge, _paused)),
      _ when onRun == null => const SizedBox.shrink(),
      TaskState.failed => OutlinedButton(
        onPressed: onRun,
        child: Text(l.taskRunAgain),
      ),
      _ => OutlinedButton(onPressed: onRun, child: Text(l.taskRun)),
    };
    return Container(
      padding: EdgeInsets.symmetric(vertical: phone ? 12 : 16),
      decoration: BoxDecoration(
        border: widget.last
            ? null
            : Border(
                bottom: BorderSide(color: skin.text.withValues(alpha: .06)),
              ),
      ),
      child: Row(
        children: [
          TaskRing(view.state, view.share, size: phone ? 46 : 56),
          SizedBox(width: phone ? 14 : 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        widget.name,
                        style: TextStyle(
                          fontSize: phone ? 15 : 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (widget.info.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      InfoButton(
                        open: _open,
                        onTap: () => setState(() => _open = !_open),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  view.line,
                  style: TextStyle(fontSize: phone ? 13 : 14, color: lineColor),
                ),
                if (view.sub case final sub?)
                  Text(sub, style: TextStyle(fontSize: 12, color: skin.muted)),
                if (_open) InfoText(widget.info),
              ],
            ),
          ),
          const SizedBox(width: 12),
          control,
        ],
      ),
    );
  }
}
