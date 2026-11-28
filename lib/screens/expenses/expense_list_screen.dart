import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/catalog.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/expense_tile.dart';
import '../../widgets/ui.dart';
import 'expense_form_screen.dart';

class ExpenseFilter {
  DateTimeRange? range;
  String rangeLabel = 'Any time';
  Set<String> partners = {};
  Set<String> categories = {};
  Set<String> modes = {};
  bool includeCancelled = true;

  int get count =>
      (range != null ? 1 : 0) + (partners.isNotEmpty ? 1 : 0) + (categories.isNotEmpty ? 1 : 0) + (modes.isNotEmpty ? 1 : 0) + (includeCancelled ? 0 : 1);

  ExpenseFilter copy() => ExpenseFilter()
    ..range = range
    ..rangeLabel = rangeLabel
    ..partners = {...partners}
    ..categories = {...categories}
    ..modes = {...modes}
    ..includeCancelled = includeCancelled;

  bool matches(Expense e) {
    if (!includeCancelled && !e.isActive) return false;
    if (range != null) {
      final d = dayOnly(e.date);
      if (d.isBefore(dayOnly(range!.start)) || d.isAfter(dayOnly(range!.end))) return false;
    }
    if (partners.isNotEmpty && !partners.any(e.involves)) return false;
    if (categories.isNotEmpty && !categories.contains(e.categoryId)) return false;
    if (modes.isNotEmpty && !modes.contains(e.paymentMode)) return false;
    return true;
  }
}

class ExpenseListScreen extends StatefulWidget {
  const ExpenseListScreen({super.key});

  @override
  State<ExpenseListScreen> createState() => _ExpenseListScreenState();
}

class _ExpenseListScreenState extends State<ExpenseListScreen> {
  final _search = TextEditingController();
  var _filter = ExpenseFilter();
  bool _mineOnly = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matchesQuery(Expense e, String q) {
    if (q.isEmpty) return true;
    final hay = '${e.description} ${e.vendor} ${e.categoryName} ${e.code} ${e.paidByName} ${e.splitNames.join(' ')} ${e.notes} ${e.amount.toStringAsFixed(0)}'.toLowerCase();
    return q.toLowerCase().split(' ').where((w) => w.isNotEmpty).every(hay.contains);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final q = _search.text.trim();
    final list = s.expenses
        .where((e) => _filter.matches(e) && _matchesQuery(e, q) && (!_mineOnly || e.involves(s.me?.id ?? '')))
        .toList();
    final total = list.where((e) => e.isActive).fold<double>(0, (a, e) => a + e.amount);
    final filtering = q.isNotEmpty || _filter.count > 0 || _mineOnly;

    // Group by day.
    final groups = <DateTime, List<Expense>>{};
    for (final e in list) {
      groups.putIfAbsent(dayOnly(e.date), () => []).add(e);
    }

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
                      child: Text('Expenses', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                    ),
                    HeaderIconButton(
                      icon: Icons.tune_rounded,
                      tooltip: 'Filters',
                      badge: _filter.count > 0,
                      onTap: _openFilters,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${list.where((e) => e.isActive).length} ${filtering ? 'matching' : 'active'} · ${inr(total)}',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search description, vendor, ID, amount…',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: q.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => setState(_search.clear),
                          ),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 54,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              children: [
                _chip('Mine only', _mineOnly, () => setState(() => _mineOnly = !_mineOnly), Icons.person_rounded),
                _chip(_filter.rangeLabel, _filter.range != null, _openFilters, Icons.calendar_month_rounded),
                _chip(
                  _filter.partners.isEmpty ? 'All partners' : '${_filter.partners.length} partner${_filter.partners.length > 1 ? 's' : ''}',
                  _filter.partners.isNotEmpty,
                  _openFilters,
                  Icons.groups_rounded,
                ),
                _chip(
                  _filter.categories.isEmpty ? 'All categories' : '${_filter.categories.length} categor${_filter.categories.length > 1 ? 'ies' : 'y'}',
                  _filter.categories.isNotEmpty,
                  _openFilters,
                  Icons.category_rounded,
                ),
                if (_filter.count > 0 || _mineOnly)
                  TextButton(
                    onPressed: () => setState(() {
                      _filter = ExpenseFilter();
                      _mineOnly = false;
                    }),
                    child: const Text('Clear'),
                  ),
              ],
            ),
          ),
          Expanded(
            child: !s.expensesLoaded
                ? const LoadingView()
                : list.isEmpty
                    ? SingleChildScrollView(
                        child: filtering
                            ? const EmptyState(
                                art: Illustration.search,
                                title: 'Nothing matches',
                                message: 'Try another word or clear the filters.',
                              )
                            : EmptyState(
                                art: Illustration.expenses,
                                title: 'No expenses yet',
                                message: 'Tap + to add the first bill. Every partner sees it instantly.',
                                actionLabel: 'Add expense',
                                onAction: () =>
                                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ExpenseFormScreen())),
                              ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
                        children: [
                          for (final entry in groups.entries) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                              child: Row(
                                children: [
                                  Text(relativeDay(entry.key),
                                      style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.inkSoft, fontSize: 13)),
                                  const Spacer(),
                                  Text(
                                    inr(entry.value.where((e) => e.isActive).fold<double>(0, (a, e) => a + e.amount)),
                                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.inkFaint, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                            for (final e in entry.value) ExpenseTile(expense: e),
                          ],
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool on, VoidCallback onTap, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        selected: on,
        onSelected: (_) => onTap(),
        showCheckmark: false,
        avatar: Icon(icon, size: 17, color: on ? AppColors.purple : AppColors.inkSoft),
        label: Text(label),
        labelStyle: TextStyle(color: on ? AppColors.purple : AppColors.ink, fontWeight: FontWeight.w700, fontSize: 13),
        side: BorderSide(color: on ? AppColors.purple.withValues(alpha: 0.4) : AppColors.line),
      ),
    );
  }

  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<ExpenseFilter>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FilterSheet(initial: _filter.copy()),
    );
    if (result != null) setState(() => _filter = result);
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial});
  final ExpenseFilter initial;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late final ExpenseFilter f = widget.initial;

  void _preset(String label, DateTimeRange? r) => setState(() {
        f.range = r;
        f.rangeLabel = label;
      });

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final now = DateTime.now();
    final today = dayOnly(now);
    final presets = <(String, DateTimeRange?)>[
      ('Any time', null),
      ('Today', DateTimeRange(start: today, end: today)),
      ('This week', DateTimeRange(start: today.subtract(Duration(days: today.weekday - 1)), end: today)),
      ('This month', DateTimeRange(start: DateTime(now.year, now.month), end: today)),
      ('Last 30 days', DateTimeRange(start: today.subtract(const Duration(days: 29)), end: today)),
    ];

    Widget chip(String label, bool on, VoidCallback tap, {Widget? avatar}) => FilterChip(
          label: Text(label),
          selected: on,
          avatar: avatar,
          showCheckmark: avatar == null,
          checkmarkColor: AppColors.purple,
          onSelected: (_) => setState(tap),
        );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (_, scroll) => Column(
        children: [
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              children: [
                const Text('Filter expenses', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SectionHeader('Date'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final (label, r) in presets) chip(label, f.rangeLabel == label, () => _preset(label, r)),
                  ActionChip(
                    avatar: const Icon(Icons.date_range_rounded, size: 18),
                    label: Text(f.range != null && !presets.any((p) => p.$1 == f.rangeLabel) ? f.rangeLabel : 'Custom…'),
                    onPressed: () async {
                      final r = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(now.year + 1),
                        initialDateRange: f.range,
                      );
                      if (r != null) _preset('${fmtDateShort(r.start)} – ${fmtDateShort(r.end)}', r);
                    },
                  ),
                ]),
                const SectionHeader('Partner (paid or shared)'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final u in s.partners)
                    chip(
                      firstName(u.name),
                      f.partners.contains(u.id),
                      () => f.partners.contains(u.id) ? f.partners.remove(u.id) : f.partners.add(u.id),
                      avatar: Avatar(name: u.name, id: u.id, size: 22),
                    ),
                ]),
                const SectionHeader('Category'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final c in s.categories)
                    chip(
                      c.name,
                      f.categories.contains(c.id),
                      () => f.categories.contains(c.id) ? f.categories.remove(c.id) : f.categories.add(c.id),
                      avatar: Icon(iconForKey(c.icon), size: 18, color: Color(c.color)),
                    ),
                ]),
                const SectionHeader('Payment mode'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final m in paymentModes)
                    chip(
                      m.label,
                      f.modes.contains(m.key),
                      () => f.modes.contains(m.key) ? f.modes.remove(m.key) : f.modes.add(m.key),
                      avatar: Icon(m.icon, size: 18, color: AppColors.purple),
                    ),
                ]),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show cancelled records', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Cancelled expenses never count in totals.'),
                  value: f.includeCancelled,
                  onChanged: (v) => setState(() => f.includeCancelled = v),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: SoftButton(
                      label: 'Reset',
                      icon: Icons.restart_alt_rounded,
                      onPressed: () => Navigator.pop(context, ExpenseFilter()),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: GradientButton(label: 'Apply', icon: Icons.check_rounded, onPressed: () => Navigator.pop(context, f)),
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
