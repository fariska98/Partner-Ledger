import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/catalog.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../data/repository.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';
import 'expense_form_screen.dart';

class ExpenseDetailScreen extends StatelessWidget {
  const ExpenseDetailScreen({super.key, required this.expenseId});
  final String expenseId;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final e = s.expenses.where((x) => x.id == expenseId).firstOrNull;
    if (e == null) {
      return const GradientPage(
        title: 'Expense',
        body: EmptyState(art: Illustration.search, title: 'Not found', message: 'This expense is no longer available.'),
      );
    }
    final me = s.me;
    if (me == null) return const Scaffold(); // signed out mid-frame
    final cat = s.categoryById(e.categoryId);
    final mine = e.paidBy == me.id;
    final canEdit = mine && e.isActive;
    final canCancel = e.isActive && (mine || me.isAdmin);

    Future<void> cancel() async {
      final reason = await askReason(
        context,
        title: mine ? 'Cancel this expense?' : 'Cancel ${firstName(e.paidByName)}\'s expense?',
        hint: 'Reason (e.g. duplicate entry, wrong amount)',
        confirm: 'Cancel expense',
      );
      if (reason == null || !context.mounted) return;
      try {
        await s.repo.cancelExpense(e, reason);
        if (context.mounted) showSnack(context, 'Expense cancelled. It stays in the history but no longer counts.');
      } on AppException catch (err) {
        if (context.mounted) showSnack(context, err.message, error: true);
      }
    }

    return Scaffold(
      body: PatternBackground(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: GradientHeader(
                padding: EdgeInsets.fromLTRB(8, MediaQuery.paddingOf(context).top + 6, 20, 26),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                        ),
                        Expanded(
                          child: Text(e.code,
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                        ),
                        if (canEdit)
                          HeaderIconButton(
                            icon: Icons.edit_rounded,
                            tooltip: 'Edit',
                            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExpenseFormScreen(existing: e))),
                          ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 12, top: 10),
                      child: Row(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                            alignment: Alignment.center,
                            child: Icon(iconForKey(cat?.icon ?? 'other'), color: Color(cat?.color ?? 0xFF64748B), size: 28),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    inr(e.amount),
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 32,
                                      fontWeight: FontWeight.w800,
                                      decoration: e.isActive ? null : TextDecoration.lineThrough,
                                      decorationColor: Colors.white,
                                    ),
                                  ),
                                ),
                                Text(e.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 12, top: 14),
                      child: Wrap(spacing: 8, runSpacing: 8, children: [
                        Pill(e.isActive ? 'Active' : 'Cancelled',
                            icon: e.isActive ? Icons.check_circle_rounded : Icons.block_rounded,
                            color: e.isActive ? AppColors.success : AppColors.danger,
                            solid: true),
                        if (e.editCount > 0) Pill('Edited ${e.editCount}×', icon: Icons.history_rounded, color: AppColors.gold, solid: true),
                        if (e.isSplit)
                          Pill('Split ÷${e.splitWith.length}', icon: Icons.call_split_rounded, color: AppColors.purple, solid: true),
                        if (s.countsAsCapital(e))
                          Pill(
                            e.isSplit ? 'Counts as capital · ${inr(e.shareEach)} each' : 'Counts as ${firstName(e.paidByName)}\'s capital',
                            icon: Icons.savings_rounded,
                            color: AppColors.goldDeep,
                            solid: true,
                          ),
                        if (e.billUrls.isNotEmpty)
                          Pill('${e.billUrls.length} bill${e.billUrls.length > 1 ? 's' : ''}', icon: Icons.attach_file_rounded, color: AppColors.info, solid: true),
                      ]),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
              sliver: SliverList.list(
                children: [
                  if (!e.isActive)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.danger.withValues(alpha: 0.25)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.block_rounded, color: AppColors.danger),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Cancelled by ${e.cancelledByName}${e.cancelledAt != null ? ' on ${fmtDateTime(e.cancelledAt!)}' : ''}.\n'
                              'Reason: ${e.cancelReason.isEmpty ? '—' : e.cancelReason}\n'
                              'Not included in any totals.',
                              style: const TextStyle(height: 1.45, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  AppCard(
                    child: Column(
                      children: [
                        InfoRow(
                          icon: Icons.person_rounded,
                          label: 'Paid by',
                          value: mine ? '${e.paidByName} (you)' : e.paidByName,
                          trailing: Avatar(name: e.paidByName, id: e.paidBy, size: 32),
                        ),
                        InfoRow(icon: Icons.event_rounded, label: 'Date spent', value: fmtDay(e.date)),
                        InfoRow(icon: Icons.category_rounded, label: 'Category', value: e.categoryName),
                        InfoRow(icon: Icons.storefront_rounded, label: 'Paid to', value: e.vendor),
                        InfoRow(icon: paymentModeFor(e.paymentMode).icon, label: 'Payment mode', value: paymentLabel(e.paymentMode)),
                        if (e.isSplit)
                          InfoRow(
                            icon: Icons.call_split_rounded,
                            label: 'Split equally',
                            value: '${inr(e.shareEach)} each · ${e.splitWith.length} partners',
                          ),
                        if (e.notes.isNotEmpty) InfoRow(icon: Icons.sticky_note_2_rounded, label: 'Notes', value: e.notes),
                        InfoRow(icon: Icons.schedule_rounded, label: 'Recorded', value: fmtDateTime(e.createdAt)),
                        if (e.editCount > 0) InfoRow(icon: Icons.update_rounded, label: 'Last updated', value: fmtDateTime(e.updatedAt)),
                      ],
                    ),
                  ),
                  if (e.isSplit) ...[
                    SectionHeader('Split between', trailing: Pill('${e.splitWith.length} partners', icon: Icons.call_split_rounded)),
                    AppCard(
                      child: Column(
                        children: [
                          for (var i = 0; i < e.splitWith.length; i++)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  Avatar(
                                    name: i < e.splitNames.length ? e.splitNames[i] : '?',
                                    id: e.splitWith[i],
                                    size: 30,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      (i < e.splitNames.length ? e.splitNames[i] : 'Partner') +
                                          (e.splitWith[i] == me.id ? ' (you)' : ''),
                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  Text(inr(e.shareEach), style: const TextStyle(fontWeight: FontWeight.w800)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (e.billUrls.isNotEmpty) ...[
                    const SectionHeader('Bills & receipts'),
                    GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      children: [
                        for (var i = 0; i < e.billUrls.length; i++)
                          GestureDetector(
                            onTap: () => openImageViewer(context, e.billUrls, i),
                            child: ClipRRect(borderRadius: BorderRadius.circular(16), child: AttachmentImage(e.billUrls[i])),
                          ),
                      ],
                    ),
                  ],
                  const SectionHeader('History'),
                  _HistoryTimeline(expenseId: e.id),
                  if (canEdit || canCancel) ...[
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        if (canCancel)
                          Expanded(
                            child: SoftButton(
                              label: mine ? 'Cancel' : 'Cancel (admin)',
                              icon: Icons.block_rounded,
                              color: AppColors.danger,
                              onPressed: cancel,
                            ),
                          ),
                        if (canEdit && canCancel) const SizedBox(width: 12),
                        if (canEdit)
                          Expanded(
                            child: GradientButton(
                              label: 'Edit',
                              icon: Icons.edit_rounded,
                              height: 50,
                              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExpenseFormScreen(existing: e))),
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (!mine && e.isActive)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Row(
                        children: [
                          const Icon(Icons.lock_rounded, size: 16, color: AppColors.inkFaint),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Only ${firstName(e.paidByName)} can edit this expense.',
                              style: const TextStyle(color: AppColors.inkFaint, fontSize: 12.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryTimeline extends StatelessWidget {
  const _HistoryTimeline({required this.expenseId});
  final String expenseId;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<AppState>().repo;
    return StreamBuilder<List<HistoryEntry>>(
      stream: repo.watchExpenseHistory(expenseId),
      builder: (context, snap) {
        final items = snap.data ?? const <HistoryEntry>[];
        if (!snap.hasData) return const Padding(padding: EdgeInsets.all(16), child: LoadingView());
        if (items.isEmpty) {
          return const AppCard(child: Text('No history recorded.', style: TextStyle(color: AppColors.inkSoft)));
        }
        return AppCard(
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) _HistoryItem(entry: items[i], last: i == items.length - 1),
            ],
          ),
        );
      },
    );
  }
}

class _HistoryItem extends StatelessWidget {
  const _HistoryItem({required this.entry, required this.last});
  final HistoryEntry entry;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final (icon, color, verb) = switch (entry.action) {
      'created' => (Icons.add_rounded, AppColors.success, 'added this expense'),
      'cancelled' => (Icons.block_rounded, AppColors.danger, 'cancelled this expense'),
      _ => (Icons.edit_rounded, AppColors.purple, 'edited'),
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
                child: Icon(icon, size: 16, color: color),
              ),
              if (!last) Expanded(child: Container(width: 2, color: AppColors.line)),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 16, top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(TextSpan(children: [
                    TextSpan(text: entry.byName, style: const TextStyle(fontWeight: FontWeight.w800)),
                    TextSpan(text: ' $verb'),
                  ])),
                  Text(fmtDateTime(entry.at), style: const TextStyle(color: AppColors.inkFaint, fontSize: 12)),
                  if (entry.note.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('“${entry.note}”', style: const TextStyle(color: AppColors.inkSoft, fontStyle: FontStyle.italic)),
                    ),
                  for (final c in entry.changes.entries)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10)),
                        child: Text.rich(
                          TextSpan(style: const TextStyle(fontSize: 12.5), children: [
                            TextSpan(text: '${c.key}: ', style: const TextStyle(fontWeight: FontWeight.w700)),
                            TextSpan(
                              text: c.value.first.isEmpty ? '—' : c.value.first,
                              style: const TextStyle(decoration: TextDecoration.lineThrough, color: AppColors.inkFaint),
                            ),
                            const TextSpan(text: '  →  '),
                            TextSpan(text: c.value.last.isEmpty ? '—' : c.value.last, style: const TextStyle(fontWeight: FontWeight.w700)),
                          ]),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
