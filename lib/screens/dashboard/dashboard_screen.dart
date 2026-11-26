import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/charts.dart';
import '../../widgets/expense_tile.dart';
import '../../widgets/ui.dart';
import '../contributions/contributions_screen.dart';
import '../expenses/expense_form_screen.dart';
import '../home/home_shell.dart';
import '../meetings/meeting_detail_screen.dart';
import '../meetings/meeting_form_screen.dart';
import '../reports/reports_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final me = s.me;
    if (me == null) return const SizedBox.shrink(); // signed out mid-frame
    final recent = s.expenses.take(5).toList();
    final next = s.nextMeeting;

    return PatternBackground(
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _Header(state: s, me: me)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 120),
            sliver: SliverList.list(
              children: [
                _QuickActions(state: s),
                if (s.repo.isDemo) ...[const SizedBox(height: 14), const _DemoBanner()],
                if (next != null) ...[
                  const SectionHeader('Next meeting'),
                  _NextMeetingCard(meeting: next, state: s),
                ],
                SectionHeader('Spent by partner',
                    actionLabel: 'Reports',
                    onAction: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReportsScreen()))),
                AppCard(child: _PartnerBars(state: s)),
                const SectionHeader('Where the money went'),
                AppCard(child: CategoryDonut(totals: s.categoryTotals())),
                SectionHeader('Recent expenses', actionLabel: recent.isEmpty ? null : 'See all', onAction: () => HomeShell.goTo(context, 1)),
                if (!s.expensesLoaded)
                  const Padding(padding: EdgeInsets.all(24), child: LoadingView())
                else if (recent.isEmpty)
                  EmptyState(
                    art: Illustration.expenses,
                    title: 'No expenses yet',
                    message: 'Add the first bill — advance, rent, interior work, anything spent for the shop.',
                    actionLabel: 'Add expense',
                    onAction: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ExpenseFormScreen())),
                    compact: true,
                  )
                else
                  for (final e in recent) ExpenseTile(expense: e, showDate: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.state, required this.me});
  final AppState state;
  final AppUser me;

  @override
  Widget build(BuildContext context) {
    final hour = DateTime.now().hour;
    final greet = hour < 12 ? 'Good morning' : (hour < 17 ? 'Good afternoon' : 'Good evening');
    return GradientHeader(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$greet, ${firstName(me.name)} 👋',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 14, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(state.config.shopName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.2)),
                  ],
                ),
              ),
              Avatar(name: me.name, id: me.id, size: 46, ring: true),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Total pre-opening spend',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontWeight: FontWeight.w600)),
                    const Spacer(),
                    const Pill('Live', icon: Icons.bolt_rounded, color: AppColors.gold, solid: true),
                  ],
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(inr(state.totalExpense),
                      style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _MiniStat(label: 'Capital raised', value: inrCompact(state.totalCapital), icon: Icons.savings_rounded),
                    _divider(),
                    _MiniStat(label: 'Paid by you', value: inrCompact(state.spentBy(me.id)), icon: Icons.person_rounded),
                    _divider(),
                    _MiniStat(label: 'Entries', value: '${state.activeExpenses.length}', icon: Icons.receipt_rounded),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() => Container(width: 1, height: 34, color: Colors.white.withValues(alpha: 0.2), margin: const EdgeInsets.symmetric(horizontal: 10));
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value, required this.icon});
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: AppColors.gold),
              const SizedBox(width: 4),
              Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 11.5)),
              ),
            ],
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
          ),
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    void push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    final items = [
      (Icons.add_card_rounded, 'Add\nexpense', AppColors.purple, () => push(const ExpenseFormScreen())),
      (Icons.savings_rounded, 'Capital', AppColors.goldDeep, () => push(const ContributionsScreen())),
      (
        Icons.event_available_rounded,
        state.canManageMeetings ? 'New\nmeeting' : 'Meetings',
        AppColors.berry,
        () => state.canManageMeetings ? push(const MeetingFormScreen()) : HomeShell.goTo(context, 2),
      ),
      (Icons.insights_rounded, 'Reports', AppColors.info, () => push(const ReportsScreen())),
    ];
    return Row(
      children: [
        for (final (icon, label, color, onTap) in items)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: AppCard(
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
                onTap: onTap,
                child: Column(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [color.withValues(alpha: 0.14), color.withValues(alpha: 0.26)],
                        ),
                      ),
                      child: Icon(icon, color: color),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 32,
                      child: Text(label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, height: 1.2)),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _PartnerBars extends StatelessWidget {
  const _PartnerBars({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final spend = state.spendByPartner;
    final partners = [...state.partners]..sort((a, b) => (spend[b.id] ?? 0).compareTo(spend[a.id] ?? 0));
    final max = spend.values.fold<double>(0, (m, v) => v > m ? v : m);
    if (partners.isEmpty) return const LoadingView();
    return Column(
      children: [
        for (final p in partners)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                Avatar(name: p.name, id: p.id, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              p.id == state.me?.id ? '${p.name} (you)' : p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontWeight: FontWeight.w700, color: p.active ? AppColors.ink : AppColors.inkFaint),
                            ),
                          ),
                          Text(inr(spend[p.id] ?? 0), style: const TextStyle(fontWeight: FontWeight.w800)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      SoftBar(value: max == 0 ? 0 : (spend[p.id] ?? 0) / max, color: AppColors.forKey(p.id)),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _NextMeetingCard extends StatelessWidget {
  const _NextMeetingCard({required this.meeting, required this.state});
  final Meeting meeting;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final attendees = meeting.attendeeIds.map(state.userById).whereType<AppUser>().toList();
    return AppCard(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MeetingDetailScreen(meetingId: meeting.id))),
      child: Row(
        children: [
          Container(
            width: 58,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(gradient: AppColors.headerGradient, borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                Text('${meeting.dateTime.day}', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                Text(fmtMonth(meeting.dateTime).split(' ').first.toUpperCase(),
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(meeting.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 3),
                Text('${relativeDay(meeting.dateTime)} · ${fmtTime(meeting.dateTime)}',
                    style: const TextStyle(color: AppColors.inkSoft, fontSize: 12.5)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    AvatarStack(users: attendees, size: 24),
                    const SizedBox(width: 8),
                    Pill(meeting.online ? 'Online' : 'In person',
                        icon: meeting.online ? Icons.videocam_rounded : Icons.place_rounded, color: AppColors.berry),
                  ],
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.inkFaint),
        ],
      ),
    );
  }
}

class _DemoBanner extends StatelessWidget {
  const _DemoBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7E6),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
      ),
      child: const Row(
        children: [
          Icon(Icons.science_rounded, color: AppColors.goldDeep),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Demo mode — sample data, nothing is saved. Connect Firebase to use it for real.',
              style: TextStyle(fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w600, color: Color(0xFF7C4A03)),
            ),
          ),
        ],
      ),
    );
  }
}
