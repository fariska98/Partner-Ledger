import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/catalog.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../data/repository.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final totals = {for (final e in s.categoryTotals()) e.key: e.value};

    void edit(ExpenseCategory? c) =>
        showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => _CategorySheet(existing: c));

    return GradientPage(
      title: 'Categories',
      subtitle: 'Every expense needs one main category',
      actions: [HeaderIconButton(icon: Icons.add_rounded, tooltip: 'Add category', onTap: () => edit(null))],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          for (final c in s.categories)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                padding: const EdgeInsets.all(12),
                onTap: () => edit(c),
                child: Opacity(
                  opacity: c.active ? 1 : 0.5,
                  child: Row(
                    children: [
                      CategoryIcon(iconKey: c.icon, color: c.color),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text(c.active ? (c.hint.isEmpty ? '—' : c.hint) : 'Disabled — hidden when adding expenses',
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.inkSoft, fontSize: 12.5)),
                          ],
                        ),
                      ),
                      Text(inrCompact(totals[c.id] ?? 0), style: const TextStyle(fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CategorySheet extends StatefulWidget {
  const _CategorySheet({this.existing});
  final ExpenseCategory? existing;

  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _hint = TextEditingController(text: widget.existing?.hint ?? '');
  late String _icon = widget.existing?.icon ?? 'misc';
  late int _color = widget.existing?.color ?? categoryColors.first;
  late bool _active = widget.existing?.active ?? true;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _hint.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      showSnack(context, 'Give the category a name.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await context.read<AppState>().repo.saveCategory(ExpenseCategory(
            id: widget.existing?.id ?? '',
            name: _name.text.trim(),
            hint: _hint.text.trim(),
            icon: _icon,
            color: _color,
            active: _active,
            order: widget.existing?.order ?? 0,
          ));
      if (mounted) Navigator.pop(context);
    } on AppException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CategoryIcon(iconKey: _icon, color: _color, size: 48),
                const SizedBox(width: 12),
                Text(widget.existing == null ? 'New category' : 'Edit category',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 16),
            TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Name')),
            const SizedBox(height: 12),
            TextField(controller: _hint, decoration: const InputDecoration(labelText: 'Examples (shown as a hint)')),
            const SectionHeader('Icon'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final k in categoryIcons.keys)
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => _icon = k),
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: _icon == k ? Color(_color).withValues(alpha: 0.15) : AppColors.surface,
                        border: Border.all(color: _icon == k ? Color(_color) : AppColors.line, width: _icon == k ? 2 : 1),
                      ),
                      child: Icon(iconForKey(k), color: _icon == k ? Color(_color) : AppColors.inkSoft),
                    ),
                  ),
              ],
            ),
            const SectionHeader('Colour'),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final c in categoryColors)
                  GestureDetector(
                    onTap: () => setState(() => _color = c),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: [if (_color == c) BoxShadow(color: Color(c), blurRadius: 0, spreadRadius: 2)],
                      ),
                      child: _color == c ? const Icon(Icons.check_rounded, color: Colors.white, size: 18) : null,
                    ),
                  ),
              ],
            ),
            if (widget.existing != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Active', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Disabled categories keep their old expenses.'),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
              ),
            const SizedBox(height: 16),
            GradientButton(label: 'Save', icon: Icons.check_rounded, loading: _busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
