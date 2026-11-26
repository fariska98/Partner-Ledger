import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../state/app_state.dart';
import 'ui.dart';

/// Donut of spend per category with a legend. Uses category colours.
class CategoryDonut extends StatefulWidget {
  const CategoryDonut({super.key, required this.totals, this.maxLegend = 5});
  final List<MapEntry<String, double>> totals;
  final int maxLegend;

  @override
  State<CategoryDonut> createState() => _CategoryDonutState();
}

class _CategoryDonutState extends State<CategoryDonut> {
  int _touched = -1;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final total = widget.totals.fold<double>(0, (s, e) => s + e.value);
    if (total <= 0) {
      return const EmptyState(
        art: Illustration.reports,
        title: 'No spending yet',
        message: 'Category totals appear after the first expense.',
        compact: true,
      );
    }
    Color colorOf(String id) => Color(state.categoryById(id)?.color ?? 0xFF64748B);
    final focus = _touched >= 0 && _touched < widget.totals.length ? widget.totals[_touched] : null;

    return Column(
      children: [
        SizedBox(
          height: 190,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  sectionsSpace: 3,
                  centerSpaceRadius: 58,
                  startDegreeOffset: -90,
                  pieTouchData: PieTouchData(
                    touchCallback: (event, resp) {
                      if (!event.isInterestedForInteractions || resp?.touchedSection == null) {
                        if (_touched != -1) setState(() => _touched = -1);
                        return;
                      }
                      setState(() => _touched = resp!.touchedSection!.touchedSectionIndex);
                    },
                  ),
                  sections: [
                    for (var i = 0; i < widget.totals.length; i++)
                      PieChartSectionData(
                        value: widget.totals[i].value,
                        color: colorOf(widget.totals[i].key),
                        radius: i == _touched ? 34 : 28,
                        showTitle: false,
                      ),
                  ],
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    focus == null ? 'Total' : (state.categoryById(focus.key)?.name ?? 'Other'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.inkSoft, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  Text(inrCompact(focus?.value ?? total), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                  if (focus != null)
                    Text('${(focus.value / total * 100).toStringAsFixed(1)}%',
                        style: const TextStyle(color: AppColors.purple, fontWeight: FontWeight.w700, fontSize: 12)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final e in widget.totals.take(widget.maxLegend))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: colorOf(e.key), shape: BoxShape.circle)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(state.categoryById(e.key)?.name ?? 'Other',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                Text('${(e.value / total * 100).toStringAsFixed(0)}%', style: const TextStyle(color: AppColors.inkFaint, fontSize: 12.5)),
                const SizedBox(width: 12),
                SizedBox(
                  width: 92,
                  child: Text(inr(e.value), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        if (widget.totals.length > widget.maxLegend)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('+ ${widget.totals.length - widget.maxLegend} more categories',
                style: const TextStyle(color: AppColors.inkFaint, fontSize: 12.5)),
          ),
      ],
    );
  }
}

/// Monthly spend bars.
class MonthlyBars extends StatelessWidget {
  const MonthlyBars({super.key, required this.byMonth});
  final List<MapEntry<DateTime, double>> byMonth;

  @override
  Widget build(BuildContext context) {
    final maxY = byMonth.fold<double>(0, (m, e) => e.value > m ? e.value : m);
    return SizedBox(
      height: 180,
      child: BarChart(
        BarChartData(
          maxY: maxY * 1.2,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: maxY <= 0 ? 1 : maxY / 3,
            getDrawingHorizontalLine: (_) => const FlLine(color: AppColors.line, strokeWidth: 1, dashArray: [4, 4]),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: const AxisTitles(),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                getTitlesWidget: (v, meta) {
                  final i = v.toInt();
                  if (i < 0 || i >= byMonth.length) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(fmtMonth(byMonth[i].key),
                        style: const TextStyle(fontSize: 11, color: AppColors.inkSoft, fontWeight: FontWeight.w600)),
                  );
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => AppColors.ink,
              getTooltipItem: (group, _, rod, _) =>
                  BarTooltipItem(inr(rod.toY), const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ),
          barGroups: [
            for (var i = 0; i < byMonth.length; i++)
              BarChartGroupData(x: i, barRods: [
                BarChartRodData(
                  toY: byMonth[i].value,
                  width: 22,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                  gradient: const LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [AppColors.purple, AppColors.berry],
                  ),
                ),
              ]),
          ],
        ),
      ),
    );
  }
}
