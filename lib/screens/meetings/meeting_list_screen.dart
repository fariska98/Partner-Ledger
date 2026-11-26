import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';
import 'meeting_detail_screen.dart';
import 'meeting_form_screen.dart';

class MeetingListScreen extends StatefulWidget {
  const MeetingListScreen({super.key});

  @override
  State<MeetingListScreen> createState() => _MeetingListScreenState();
}

class _MeetingListScreenState extends State<MeetingListScreen> {
  bool _upcoming = true;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final now = DateTime.now();
    final upcoming = s.meetings.where((m) => m.dateTime.isAfter(now)).toList()..sort((a, b) => a.dateTime.compareTo(b.dateTime));
    final past = s.meetings.where((m) => !m.dateTime.isAfter(now)).toList();
    final list = _upcoming ? upcoming : past;

    return PatternBackground(
      child: Column(
        children: [
          GradientHeader(
            radius: 28,
            padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 14, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text('Meetings', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                    ),
                    if (s.canManageMeetings)
                      HeaderIconButton(
                        icon: Icons.add_rounded,
                        tooltip: 'Schedule meeting',
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MeetingFormScreen())),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text('Agenda, minutes, decisions & action items',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontWeight: FontWeight.w600)),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(16)),
                  child: Row(
                    children: [
                      _seg('Upcoming', upcoming.length, _upcoming, () => setState(() => _upcoming = true)),
                      _seg('Past', past.length, !_upcoming, () => setState(() => _upcoming = false)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? SingleChildScrollView(
                    child: EmptyState(
                      art: Illustration.meetings,
                      title: _upcoming ? 'No meetings scheduled' : 'No past meetings',
                      message: _upcoming
                          ? (s.canManageMeetings
                              ? 'Schedule the weekly partners meeting and add the agenda in advance.'
                              : 'When the admin schedules a meeting it will show up here.')
                          : 'Minutes of finished meetings will be kept here for reference.',
                      actionLabel: _upcoming && s.canManageMeetings ? 'Schedule meeting' : null,
                      onAction: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MeetingFormScreen())),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
                    itemCount: list.length,
                    itemBuilder: (_, i) => MeetingCard(meeting: list[i]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _seg(String label, int count, bool on, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(color: on ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(12)),
          alignment: Alignment.center,
          child: Text('$label · $count',
              style: TextStyle(fontWeight: FontWeight.w800, color: on ? AppColors.purple : Colors.white)),
        ),
      ),
    );
  }
}

class MeetingCard extends StatelessWidget {
  const MeetingCard({super.key, required this.meeting});
  final Meeting meeting;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final attendees = meeting.attendeeIds.map(s.userById).whereType<AppUser>().toList();
    final past = !meeting.dateTime.isAfter(DateTime.now());
    final (label, color) = past
        ? (meeting.hasMinutes ? ('Minutes added', AppColors.success) : ('Minutes pending', AppColors.warning))
        : ('Upcoming', AppColors.info);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MeetingDetailScreen(meetingId: meeting.id))),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 58,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                gradient: past ? null : AppColors.headerGradient,
                color: past ? AppColors.lavender : null,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Text('${meeting.dateTime.day}',
                      style: TextStyle(color: past ? AppColors.purple : Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                  Text(fmtMonth(meeting.dateTime).split(' ').first.toUpperCase(),
                      style: TextStyle(color: past ? AppColors.inkSoft : Colors.white70, fontSize: 11, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(meeting.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(meeting.online ? Icons.videocam_rounded : Icons.place_rounded, size: 14, color: AppColors.inkFaint),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '${fmtTime(meeting.dateTime)} · ${meeting.venue.isEmpty ? (meeting.online ? 'Online' : 'In person') : meeting.venue}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.inkSoft, fontSize: 12.5),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      AvatarStack(users: attendees, size: 24),
                      const Spacer(),
                      Pill(label, color: color),
                    ],
                  ),
                  if (meeting.agenda.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      meeting.agenda.take(2).map((a) => '• $a').join('\n') + (meeting.agenda.length > 2 ? '\n+${meeting.agenda.length - 2} more' : ''),
                      style: const TextStyle(color: AppColors.inkSoft, fontSize: 12.5, height: 1.45),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
