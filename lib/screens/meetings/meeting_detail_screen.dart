import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../data/repository.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';
import 'meeting_form_screen.dart';

class MeetingDetailScreen extends StatelessWidget {
  const MeetingDetailScreen({super.key, required this.meetingId});
  final String meetingId;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final m = s.meetings.where((x) => x.id == meetingId).firstOrNull;
    if (m == null) {
      return const GradientPage(
        title: 'Meeting',
        body: EmptyState(art: Illustration.search, title: 'Not found', message: 'This meeting is no longer available.'),
      );
    }
    final attendees = m.attendeeIds.map(s.userById).whereType<AppUser>().toList();
    final canEdit = s.canManageMeetings;
    final past = !m.dateTime.isAfter(DateTime.now());

    return GradientPage(
      title: m.title,
      subtitle: '${fmtDay(m.dateTime)} · ${fmtTime(m.dateTime)}',
      actions: [
        if (canEdit)
          HeaderIconButton(
            icon: Icons.edit_rounded,
            tooltip: 'Edit',
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MeetingFormScreen(existing: m))),
          ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          AppCard(
            child: Column(
              children: [
                InfoRow(
                  icon: m.online ? Icons.videocam_rounded : Icons.place_rounded,
                  label: m.online ? 'Online' : 'Venue',
                  value: m.venue.isEmpty ? (m.online ? 'Link not added' : 'Not specified') : m.venue,
                ),
                InfoRow(
                  icon: Icons.groups_rounded,
                  label: '${attendees.length} attendee${attendees.length == 1 ? '' : 's'}',
                  value: attendees.map((u) => firstName(u.name)).join(', '),
                ),
                InfoRow(
                  icon: Icons.history_edu_rounded,
                  label: 'Record',
                  value: [
                    if (m.createdByName.isNotEmpty) 'Created by ${m.createdByName}',
                    if (m.updatedByName.isNotEmpty && m.updatedAt != null) 'last updated by ${m.updatedByName}, ${fmtDateTime(m.updatedAt!)}',
                  ].join(' · '),
                ),
              ],
            ),
          ),
          const SectionHeader('Agenda'),
          _NumberedCard(items: m.agenda, empty: 'No agenda points added.', icon: Icons.format_list_bulleted_rounded),
          SectionHeader('Minutes',
              actionLabel: canEdit && past && !m.hasMinutes ? 'Add minutes' : null,
              onAction: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => MeetingFormScreen(existing: m, focusMinutes: true)))),
          if (m.hasMinutes) ...[
            if (m.discussion.isNotEmpty)
              AppCard(child: Text(m.discussion, style: const TextStyle(height: 1.5))),
            const SectionHeader('Decisions'),
            _NumberedCard(items: m.decisions, empty: 'No decisions recorded.', icon: Icons.gavel_rounded, accent: AppColors.success),
          ] else
            AppCard(
              child: Row(
                children: [
                  const Icon(Icons.hourglass_top_rounded, color: AppColors.warning),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      past ? 'Minutes haven\'t been recorded yet.' : 'Minutes can be recorded after the meeting.',
                      style: const TextStyle(color: AppColors.inkSoft),
                    ),
                  ),
                ],
              ),
            ),
          _ActionItems(meeting: m),
        ],
      ),
    );
  }
}

class _NumberedCard extends StatelessWidget {
  const _NumberedCard({required this.items, required this.empty, required this.icon, this.accent = AppColors.purple});
  final List<String> items;
  final String empty;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: items.isEmpty
          ? Text(empty, style: const TextStyle(color: AppColors.inkSoft))
          : Column(
              children: [
                for (var i = 0; i < items.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                          alignment: Alignment.center,
                          child: Text('${i + 1}', style: TextStyle(color: accent, fontWeight: FontWeight.w800, fontSize: 12)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Text(items[i], style: const TextStyle(fontWeight: FontWeight.w600, height: 1.4))),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

class _ActionItems extends StatelessWidget {
  const _ActionItems({required this.meeting});
  final Meeting meeting;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return StreamBuilder<List<ActionItem>>(
      stream: s.repo.watchActions(meeting.id),
      builder: (context, snap) {
        final items = snap.data ?? const <ActionItem>[];
        final done = items.where((a) => a.status == ActionStatus.done).length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              'Action items${items.isEmpty ? '' : ' · $done/${items.length} done'}',
              actionLabel: s.canManageMeetings ? 'Add' : null,
              onAction: () => _editAction(context, null),
            ),
            if (!snap.hasData)
              const LoadingView()
            else if (items.isEmpty)
              AppCard(
                child: EmptyState(
                  art: Illustration.tasks,
                  title: 'No action items',
                  message: s.canManageMeetings ? 'Assign follow-ups to partners with a due date.' : 'Follow-ups assigned in this meeting will appear here.',
                  compact: true,
                ),
              )
            else
              for (final a in items) _ActionTile(meeting: meeting, item: a, onEdit: () => _editAction(context, a)),
          ],
        );
      },
    );
  }

  Future<void> _editAction(BuildContext context, ActionItem? existing) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ActionSheet(meetingId: meeting.id, existing: existing),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.meeting, required this.item, required this.onEdit});
  final Meeting meeting;
  final ActionItem item;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final isAssignee = item.assigneeId == s.me?.id;
    final canManage = s.canManageMeetings;
    final canChangeStatus = canManage || isAssignee;
    final color = switch (item.status) {
      ActionStatus.done => AppColors.success,
      ActionStatus.inProgress => AppColors.info,
      ActionStatus.open => item.overdue ? AppColors.danger : AppColors.warning,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        onTap: canManage ? onEdit : null,
        child: Row(
          children: [
            Avatar(name: item.assigneeName, id: item.assigneeId, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.text,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      decoration: item.status == ActionStatus.done ? TextDecoration.lineThrough : null,
                      color: item.status == ActionStatus.done ? AppColors.inkSoft : AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${isAssignee ? 'You' : firstName(item.assigneeName)}'
                    '${item.dueDate != null ? ' · due ${fmtDateShort(item.dueDate!)}' : ''}'
                    '${item.overdue ? ' · overdue' : ''}',
                    style: TextStyle(color: item.overdue ? AppColors.danger : AppColors.inkSoft, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            PopupMenuButton<ActionStatus>(
              enabled: canChangeStatus,
              tooltip: canChangeStatus ? 'Change status' : 'Only the assignee or a meeting manager can update this',
              onSelected: (st) async {
                try {
                  await s.repo.setActionStatus(meeting.id, item, st);
                } on AppException catch (e) {
                  if (context.mounted) showSnack(context, e.message, error: true);
                }
              },
              itemBuilder: (_) => [
                for (final st in ActionStatus.values) PopupMenuItem(value: st, child: Text(st.label)),
              ],
              child: Pill(item.status.label, color: color, icon: canChangeStatus ? Icons.expand_more_rounded : null),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionSheet extends StatefulWidget {
  const _ActionSheet({required this.meetingId, this.existing});
  final String meetingId;
  final ActionItem? existing;

  @override
  State<_ActionSheet> createState() => _ActionSheetState();
}

class _ActionSheetState extends State<_ActionSheet> {
  late final _text = TextEditingController(text: widget.existing?.text ?? '');
  late String? _assignee = widget.existing?.assigneeId;
  late DateTime? _due = widget.existing?.dueDate ?? DateTime.now().add(const Duration(days: 7));
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = context.read<AppState>();
    if (_text.text.trim().isEmpty || _assignee == null) {
      showSnack(context, 'Add a task and choose who will do it.', error: true);
      return;
    }
    final user = s.userById(_assignee!);
    final item = ActionItem(
      id: widget.existing?.id ?? '',
      text: _text.text.trim(),
      assigneeId: _assignee!,
      assigneeName: user?.name ?? '',
      dueDate: _due,
      status: widget.existing?.status ?? ActionStatus.open,
      createdAt: widget.existing?.createdAt,
    );
    setState(() => _busy = true);
    try {
      await s.repo.saveAction(widget.meetingId, item);
      if (mounted) Navigator.pop(context);
    } on AppException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(widget.existing == null ? 'New action item' : 'Edit action item',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                ),
                if (widget.existing != null)
                  IconButton(
                    tooltip: 'Delete',
                    icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
                    onPressed: () async {
                      await s.repo.deleteAction(widget.meetingId, widget.existing!);
                      if (context.mounted) Navigator.pop(context);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _text,
              autofocus: widget.existing == null,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'What needs to be done?', prefixIcon: Icon(Icons.task_alt_rounded)),
            ),
            const SectionHeader('Assigned to'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final u in s.activePartners)
                  ChoiceChip(
                    selected: _assignee == u.id,
                    onSelected: (_) => setState(() => _assignee = u.id),
                    avatar: Avatar(name: u.name, id: u.id, size: 22),
                    label: Text(firstName(u.name)),
                    showCheckmark: false,
                  ),
              ],
            ),
            const SectionHeader('Due date'),
            Wrap(
              spacing: 8,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.event_rounded, size: 18),
                  label: Text(_due == null ? 'No due date' : fmtDay(_due!)),
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _due ?? DateTime.now(),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (d != null) setState(() => _due = d);
                  },
                ),
                if (_due != null) ActionChip(label: const Text('Clear'), onPressed: () => setState(() => _due = null)),
              ],
            ),
            const SizedBox(height: 22),
            GradientButton(label: 'Save', icon: Icons.check_rounded, loading: _busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
