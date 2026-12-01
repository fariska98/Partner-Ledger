import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/catalog.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../../widgets/charts.dart';
import '../../widgets/ui.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final active = s.activeExpenses;

    // Month-wise spend (oldest → newest).
    final months = <DateTime, double>{};
    for (final e in active) {
      final k = DateTime(e.date.year, e.date.month);
      months[k] = (months[k] ?? 0) + e.amount;
    }
    final byMonth = months.entries.toList()..sort((a, b) => a.key.compareTo(b.key));

    final byMode = <String, double>{};
    for (final e in active) {
      byMode[e.paymentMode] = (byMode[e.paymentMode] ?? 0) + e.amount;
    }
    final modeList = byMode.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    return GradientPage(
      title: 'Reports',
      subtitle: 'Cancelled records are excluded',
      actions: [
        HeaderIconButton(
          icon: Icons.copy_all_rounded,
          tooltip: 'Copy summary',
          onTap: () {
            Clipboard.setData(ClipboardData(text: _summary(s)));
            showSnack(context, 'Summary copied — paste it in WhatsApp or email');
          },
        ),
      ],
      body: active.isEmpty && s.activeContributions.isEmpty
          ? const SingleChildScrollView(
              child: EmptyState(
                art: Illustration.reports,
                title: 'Nothing to report yet',
                message: 'Reports fill in as partners add expenses and capital is recorded.',
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _FigureCard(
                        label: 'Total expenses',
                        value: inr(s.totalExpense),
                        icon: Icons.receipt_long_rounded,
                        gradient: AppColors.headerGradient,
                        foot: '${active.length} entries',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _FigureCard(
                        label: 'Capital raised',
                        value: inr(s.totalCapital),
                        icon: Icons.savings_rounded,
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFB45309), Color(0xFFF59E0B)],
                        ),
                        foot: s.totalCapital > s.directCapital ? 'incl. ${inrCompact(s.totalCapital - s.directCapital)} bills paid' : '${s.activeContributions.length} entries',
                      ),
                    ),
                  ],
                ),
                const SectionHeader('Partner-wise: capital vs. paid'),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                  child: Column(
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Expanded(child: Text('Partner', style: _th)),
                            SizedBox(width: 96, child: Text('Capital', textAlign: TextAlign.right, style: _th)),
                            SizedBox(width: 96, child: Text('Expenses', textAlign: TextAlign.right, style: _th)),
                          ],
                        ),
                      ),
                      const Divider(),
                      for (final p in s.partners)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          child: Row(
                            children: [
                              Avatar(name: p.name, id: p.id, size: 28),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(firstName(p.name),
                                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                              ),
                              SizedBox(
                                width: 96,
                                child: Text(inr(s.capitalOf(p.id)),
                                    textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.success)),
                              ),
                              SizedBox(
                                width: 96,
                                child: Text(inr(s.spentBy(p.id)), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700)),
                              ),
                            ],
                          ),
                        ),
                      const Divider(),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Row(
                          children: [
                            const Expanded(child: Text('Total', style: TextStyle(fontWeight: FontWeight.w800))),
                            SizedBox(
                              width: 96,
                              child: Text(inr(s.totalCapital),
                                  textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.success)),
                            ),
                            SizedBox(
                              width: 96,
                              child: Text(inr(s.totalExpense), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w800)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Text(
                    '"Expenses" is each partner\'s share: bills they paid alone, plus their equal share of split expenses. '
                    '"Capital" includes bills a partner paid alone before the shop opened; split bills come from pooled money and are not added again.',
                    style: TextStyle(color: AppColors.inkFaint, fontSize: 12.5, height: 1.4),
                  ),
                ),
                const SectionHeader('By category'),
                AppCard(child: CategoryDonut(totals: s.categoryTotals(), maxLegend: 12)),
                if (byMonth.isNotEmpty) ...[
                  const SectionHeader('Month by month'),
                  AppCard(padding: const EdgeInsets.fromLTRB(12, 20, 12, 12), child: MonthlyBars(byMonth: byMonth)),
                ],
                if (modeList.isNotEmpty) ...[
                  const SectionHeader('By payment mode'),
                  AppCard(
                    child: Column(
                      children: [
                        for (final m in modeList)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Row(
                              children: [
                                Icon(paymentModeFor(m.key).icon, color: AppColors.purple, size: 22),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(child: Text(paymentLabel(m.key), style: const TextStyle(fontWeight: FontWeight.w700))),
                                          Text(inr(m.value), style: const TextStyle(fontWeight: FontWeight.w800)),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      SoftBar(value: s.totalExpense == 0 ? 0 : m.value / s.totalExpense, color: AppColors.purple),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  static const _th = TextStyle(color: AppColors.inkFaint, fontSize: 12, fontWeight: FontWeight.w700);

  String _summary(AppState s) {
    final b = StringBuffer()
      ..writeln('*${s.config.shopName} — pre-opening summary*')
      ..writeln(fmtDate(DateTime.now()))
      ..writeln()
      ..writeln('Total expenses: ${inr(s.totalExpense)} (${s.activeExpenses.length} entries)')
      ..writeln('Capital raised: ${inr(s.totalCapital)}')
      ..writeln()
      ..writeln('Partner — capital / expense share');
    for (final p in s.partners) {
      b.writeln('• ${p.name}: ${inr(s.capitalOf(p.id))} / ${inr(s.spentBy(p.id))}');
    }
    b
      ..writeln()
      ..writeln('By category');
    for (final c in s.categoryTotals()) {
      b.writeln('• ${s.categoryById(c.key)?.name ?? 'Other'}: ${inr(c.value)}');
    }
    return b.toString();
  }
}

class _FigureCard extends StatelessWidget {
  const _FigureCard({required this.label, required this.value, required this.icon, required this.gradient, required this.foot});
  final String label;
  final String value;
  final IconData icon;
  final Gradient gradient;
  final String foot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: AppColors.purple.withValues(alpha: 0.18), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Stack(
        children: [
          Positioned(right: -6, top: -6, child: Icon(icon, size: 54, color: Colors.white.withValues(alpha: 0.15))),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: Colors.white, size: 22),
              const SizedBox(height: 14),
              Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontWeight: FontWeight.w600, fontSize: 12.5)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 4),
              Text(foot, style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 11.5)),
            ],
          ),
        ],
      ),
    );
  }
}
