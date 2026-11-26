import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../data/repository.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';

/// Schedule a meeting (agenda in advance) or record its minutes afterwards.
class MeetingFormScreen extends StatefulWidget {
  const MeetingFormScreen({super.key, this.existing, this.focusMinutes = false});
  final Meeting? existing;
  final bool focusMinutes;

  @override
  State<MeetingFormScreen> createState() => _MeetingFormScreenState();
}

class _MeetingFormScreenState extends State<MeetingFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Meeting m;
  late final _title = TextEditingController(text: m.title);
  late final _venue = TextEditingController(text: m.venue);
  late final _discussion = TextEditingController(text: m.discussion);
  bool _saving = false;

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    final now = DateTime.now();
    m = widget.existing?.copy() ??
        Meeting(
          title: 'Weekly partners meeting',
          dateTime: DateTime(now.year, now.month, now.day, 19).add(Duration(days: now.hour >= 19 ? 1 : 0)),
          attendeeIds: s.activePartners.map((u) => u.id).toList(),
        );
  }

  @override
  void dispose() {
    _title.dispose();
    _venue.dispose();
    _discussion.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(context: context, initialDate: m.dateTime, firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (d != null) setState(() => m.dateTime = DateTime(d.year, d.month, d.day, m.dateTime.hour, m.dateTime.minute));
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(m.dateTime));
    if (t != null) setState(() => m.dateTime = DateTime(m.dateTime.year, m.dateTime.month, m.dateTime.day, t.hour, t.minute));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (m.attendeeIds.isEmpty) {
      showSnack(context, 'Select at least one attendee.', error: true);
      return;
    }
    m
      ..title = _title.text.trim()
      ..venue = _venue.text.trim()
      ..discussion = _discussion.text.trim();
    setState(() => _saving = true);
    try {
      await context.read<AppState>().repo.saveMeeting(m);
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, _editing ? 'Meeting saved' : 'Meeting scheduled');
    } on AppException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final showMinutes = _editing && (widget.focusMinutes || !m.dateTime.isAfter(DateTime.now()) || m.hasMinutes);

    return GradientPage(
      title: _editing ? (widget.focusMinutes ? 'Record minutes' : 'Edit meeting') : 'Schedule meeting',
      subtitle: _editing ? m.title : 'Add the agenda ahead of time',
      bottom: SafeArea(
        top: false,
        child: Container(
          color: AppColors.surface,
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
          child: GradientButton(label: 'Save', icon: Icons.check_circle_rounded, loading: _saving, onPressed: _save),
        ),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            AppCard(
              child: Column(
                children: [
                  TextFormField(
                    controller: _title,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Meeting title', prefixIcon: Icon(Icons.title_rounded)),
                    validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _PickerField(icon: Icons.event_rounded, label: 'Date', value: fmtDate(m.dateTime), onTap: _pickDate),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _PickerField(icon: Icons.schedule_rounded, label: 'Time', value: fmtTime(m.dateTime), onTap: _pickTime),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('In person'), icon: Icon(Icons.place_rounded)),
                      ButtonSegment(value: true, label: Text('Online'), icon: Icon(Icons.videocam_rounded)),
                    ],
                    selected: {m.online},
                    onSelectionChanged: (v) => setState(() => m.online = v.first),
                    style: ButtonStyle(
                      shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _venue,
                    decoration: InputDecoration(
                      labelText: m.online ? 'Meeting link' : 'Venue',
                      prefixIcon: Icon(m.online ? Icons.link_rounded : Icons.location_on_rounded),
                    ),
                  ),
                ],
              ),
            ),
            SectionHeader('Attendees (${m.attendeeIds.length})',
                actionLabel: m.attendeeIds.length == s.activePartners.length ? 'Clear' : 'All',
                onAction: () => setState(() => m.attendeeIds =
                    m.attendeeIds.length == s.activePartners.length ? [] : s.activePartners.map((u) => u.id).toList())),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final u in s.activePartners)
                  FilterChip(
                    selected: m.attendeeIds.contains(u.id),
                    onSelected: (on) => setState(() => on ? m.attendeeIds.add(u.id) : m.attendeeIds.remove(u.id)),
                    avatar: Avatar(name: u.name, id: u.id, size: 22),
                    label: Text(firstName(u.name)),
                    showCheckmark: false,
                  ),
              ],
            ),
            const SectionHeader('Agenda'),
            _EditableList(items: m.agenda, hint: 'Add agenda point', icon: Icons.format_list_bulleted_rounded, onChanged: () => setState(() {})),
            if (showMinutes) ...[
              const SectionHeader('Minutes — discussion'),
              TextFormField(
                controller: _discussion,
                maxLines: 6,
                minLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'What was discussed?'),
              ),
              const SectionHeader('Decisions taken'),
              _EditableList(items: m.decisions, hint: 'Add a decision', icon: Icons.gavel_rounded, onChanged: () => setState(() {})),
              const SizedBox(height: 8),
              const Text('Action items (who does what, by when) are added from the meeting page after saving.',
                  style: TextStyle(color: AppColors.inkFaint, fontSize: 12.5)),
            ] else if (_editing)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: SoftButton(
                  label: 'Add minutes now',
                  icon: Icons.edit_note_rounded,
                  onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => MeetingFormScreen(existing: widget.existing, focusMinutes: true)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PickerField extends StatelessWidget {
  const _PickerField({required this.icon, required this.label, required this.value, required this.onTap});
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: InputDecorator(
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
        child: Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }
}

/// A short list of text points that can be added to and removed from.
class _EditableList extends StatefulWidget {
  const _EditableList({required this.items, required this.hint, required this.icon, required this.onChanged});
  final List<String> items;
  final String hint;
  final IconData icon;
  final VoidCallback onChanged;

  @override
  State<_EditableList> createState() => _EditableListState();
}

class _EditableListState extends State<_EditableList> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _add() {
    final t = _ctrl.text.trim();
    if (t.isEmpty) return;
    widget.items.add(t);
    _ctrl.clear();
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
      child: Column(
        children: [
          for (var i = 0; i < widget.items.length; i++)
            ListTile(
              contentPadding: const EdgeInsets.only(left: 4),
              dense: true,
              leading: CircleAvatar(
                radius: 13,
                backgroundColor: AppColors.lavender,
                child: Text('${i + 1}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.purple)),
              ),
              title: Text(widget.items[i], style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              trailing: IconButton(
                icon: const Icon(Icons.remove_circle_outline_rounded, color: AppColors.inkFaint),
                onPressed: () {
                  widget.items.removeAt(i);
                  widget.onChanged();
                },
              ),
            ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => _add(),
                  decoration: InputDecoration(hintText: widget.hint, prefixIcon: Icon(widget.icon)),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: _add,
                icon: const Icon(Icons.add_rounded),
                style: IconButton.styleFrom(backgroundColor: AppColors.purple),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
