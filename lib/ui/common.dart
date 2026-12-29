import 'package:flutter/material.dart';

import '../domain/incident_rules.dart';
import 'theme.dart';

String two(int n) => n.toString().padLeft(2, '0');

String fmtDate(DateTime t) => '${t.year}-${two(t.month)}-${two(t.day)}';

String fmtDateTime(DateTime t) =>
    '${fmtDate(t)} ${two(t.hour)}:${two(t.minute)}';

/// A short label and colour for a deadline status.
({String label, Color color}) statusLabel(
  DeadlineAssessment a,
  ColorScheme scheme,
) {
  // "Report at once" has no clock to score against, so a recorded report is
  // shown as reported — never as "on time" or "late". A report can never equal
  // the instant of the event, so a clock test would always read "late".
  if (a.rule.kind == DeadlineKind.immediate &&
      (a.status == DeadlineStatus.reportedOnTime ||
          a.status == DeadlineStatus.reportedLate)) {
    return (label: 'reported', color: scheme.onSurfaceVariant);
  }
  switch (a.status) {
    case DeadlineStatus.needsRule:
      return (label: 'DEADLINE NOT SET', color: AppTheme.draftInk);
    case DeadlineStatus.noDeadline:
      return (label: 'no notice deadline', color: scheme.onSurfaceVariant);
    case DeadlineStatus.due:
      return (
        label: 'due ${fmtDateTime(a.deadline!)}',
        color: AppTheme.draftInk,
      );
    case DeadlineStatus.overdue:
      return (label: 'OVERDUE', color: AppTheme.alertInk);
    case DeadlineStatus.reportedOnTime:
      return (label: 'reported on time', color: AppTheme.okInk);
    case DeadlineStatus.reportedLate:
      return (label: 'reported late', color: AppTheme.alertInk);
  }
}

/// A pill-shaped status chip.
class StatusChip extends StatelessWidget {
  const StatusChip({required this.text, required this.color, super.key});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    );
  }
}

/// An empty-state card that never reads as "all clear": it names what is
/// missing and says so plainly.
class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          text,
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 15),
        ),
      ),
    );
  }
}

/// A section heading used down the scrolling screens.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {this.trailing, super.key});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.titleMedium),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Picks a date, defaulting to "today taken right now" so a screen left open
/// overnight does not offer yesterday.
Future<DateTime?> pickDate(BuildContext context, {DateTime? initial}) {
  final now = DateTime.now();
  return showDatePicker(
    context: context,
    initialDate: initial ?? now,
    firstDate: DateTime(now.year - 5),
    lastDate: DateTime(now.year + 1),
  );
}

/// Picks a date and time for an incident (when it happened), again anchored to
/// the moment of entry.
Future<DateTime?> pickDateTime(
  BuildContext context, {
  DateTime? initial,
}) async {
  final now = DateTime.now();
  final date = await showDatePicker(
    context: context,
    initialDate: initial ?? now,
    firstDate: DateTime(now.year - 5),
    lastDate: DateTime(now.year + 1),
  );
  if (date == null) return null;
  if (!context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial ?? now),
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}
