import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/catalog.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../data/repository.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';

const maxBills = 5;

/// Add a new expense, or edit one of your own.
class ExpenseFormScreen extends StatefulWidget {
  const ExpenseFormScreen({super.key, this.existing});
  final Expense? existing;

  @override
  State<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends State<ExpenseFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(
      text: widget.existing == null ? '' : widget.existing!.amount.toStringAsFixed(widget.existing!.amount % 1 == 0 ? 0 : 2));
  late final _description = TextEditingController(text: widget.existing?.description ?? '');
  late final _vendor = TextEditingController(text: widget.existing?.vendor ?? '');
  late final _notes = TextEditingController(text: widget.existing?.notes ?? '');
  late DateTime _date = widget.existing?.date ?? DateTime.now();
  late String? _categoryId = widget.existing?.categoryId;
  late String _mode = widget.existing?.paymentMode ?? 'cash';
  late final List<String> _keptBills = [...?widget.existing?.billUrls];
  final List<PickedImage> _newBills = [];
  late bool _split = widget.existing?.isSplit ?? false;
  late final Set<String> _splitIds = {...?widget.existing?.splitWith};
  bool _saving = false;
  bool _categoryError = false;

  bool get _editing => widget.existing != null;

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    _vendor.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      helpText: 'Date the money was spent',
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _addBill() async {
    if (_keptBills.length + _newBills.length >= maxBills) {
      showSnack(context, 'Up to $maxBills photos per expense.', error: true);
      return;
    }
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Attach bill / receipt', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: _SourceTile(icon: Icons.photo_camera_rounded, label: 'Camera', onTap: () => Navigator.pop(ctx, ImageSource.camera))),
                  const SizedBox(width: 12),
                  Expanded(child: _SourceTile(icon: Icons.photo_library_rounded, label: 'Gallery', onTap: () => Navigator.pop(ctx, ImageSource.gallery))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null) return;
    try {
      final file = await ImagePicker().pickImage(source: source, imageQuality: 70, maxWidth: 1600);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      setState(() => _newBills.add(PickedImage(bytes, file.name)));
    } catch (e) {
      if (mounted) showSnack(context, source == ImageSource.camera ? 'Camera isn\'t available here — try Gallery.' : 'Could not open the photo.', error: true);
    }
  }

  Future<void> _save() async {
    final s = context.read<AppState>();
    setState(() => _categoryError = _categoryId == null);
    if (!_form.currentState!.validate() || _categoryId == null) return;
    if (_split && _splitIds.length < 2) {
      showSnack(context, 'Pick at least 2 partners to split with.', error: true);
      return;
    }
    final cat = s.categoryById(_categoryId!);
    // Keep the partner list order so the split reads the same everywhere.
    final splitUsers = _split ? s.partners.where((u) => _splitIds.contains(u.id)).toList() : <AppUser>[];
    final draft = ExpenseDraft(
      amount: double.parse(_amount.text.replaceAll(',', '')),
      date: DateTime(_date.year, _date.month, _date.day, 12),
      categoryId: _categoryId!,
      categoryName: cat?.name ?? 'Other',
      description: _description.text.trim(),
      vendor: _vendor.text.trim(),
      paymentMode: _mode,
      notes: _notes.text.trim(),
      splitWith: [for (final u in splitUsers) u.id],
      splitNames: [for (final u in splitUsers) u.name],
    );
    setState(() => _saving = true);
    try {
      if (_editing) {
        await s.repo.updateExpense(widget.existing!, draft, keptBillUrls: _keptBills, newBills: _newBills);
      } else {
        await s.repo.addExpense(draft, _newBills);
      }
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, _editing ? 'Expense updated' : 'Expense of ${inr(draft.amount)} added');
    } on AppException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// "Split equally" switch + partner picker, for money spent from a pool
  /// several partners handed to the payer.
  Widget _splitCard(AppState s) {
    // Inactive partners stay visible only if an existing split includes them.
    final choices = s.partners.where((u) => u.active || _splitIds.contains(u.id)).toList();
    final allOn = choices.isNotEmpty && choices.every((u) => _splitIds.contains(u.id));
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _split,
            onChanged: (v) => setState(() {
              _split = v;
              if (v && _splitIds.isEmpty) _splitIds.addAll(s.activePartners.map((u) => u.id));
            }),
            secondary: const Icon(Icons.call_split_rounded, color: AppColors.purple),
            title: const Text('Split equally among partners', style: TextStyle(fontWeight: FontWeight.w800)),
            subtitle: const Text('Spent from money the partners pooled with you'),
          ),
          if (_split) ...[
            Row(
              children: [
                const Expanded(
                  child: Text('Split between', style: TextStyle(color: AppColors.inkSoft, fontWeight: FontWeight.w700)),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    if (allOn) {
                      _splitIds.clear();
                    } else {
                      _splitIds.addAll(choices.map((u) => u.id));
                    }
                  }),
                  child: Text(allOn ? 'Clear' : 'Select all'),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final u in choices)
                  FilterChip(
                    selected: _splitIds.contains(u.id),
                    onSelected: (on) => setState(() => on ? _splitIds.add(u.id) : _splitIds.remove(u.id)),
                    showCheckmark: false,
                    avatar: Avatar(name: u.name, id: u.id, size: 24),
                    label: Text(u.id == s.me?.id ? '${firstName(u.name)} (you)' : firstName(u.name)),
                    selectedColor: AppColors.purple.withValues(alpha: 0.14),
                    side: BorderSide(color: _splitIds.contains(u.id) ? AppColors.purple : AppColors.line),
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: _splitIds.contains(u.id) ? AppColors.purple : AppColors.ink,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _amount,
              builder: (context, value, _) {
                final amount = double.tryParse(value.text.replaceAll(',', '')) ?? 0;
                final n = _splitIds.length;
                final text = n < 2
                    ? 'Pick at least 2 partners'
                    : amount <= 0
                        ? 'Split equally between $n partners'
                        : '${inr(amount / n)} each · $n partners';
                return Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(right: 8, bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: n < 2 ? AppColors.danger.withValues(alpha: 0.08) : AppColors.lavender,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    text,
                    style: TextStyle(fontWeight: FontWeight.w800, color: n < 2 ? AppColors.danger : AppColors.purple),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final me = s.me;
    if (me == null) return const SizedBox.shrink(); // signed out mid-frame
    // Keep a disabled category visible when editing an old expense that uses it.
    final cats = s.categories.where((c) => c.active || c.id == _categoryId).toList();

    return GradientPage(
      title: _editing ? 'Edit expense' : 'Add expense',
      subtitle: _editing ? widget.existing!.code : 'Recorded under your name',
      bottom: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
          color: AppColors.surface,
          child: GradientButton(
            label: _editing ? 'Save changes' : 'Save expense',
            icon: Icons.check_circle_rounded,
            loading: _saving,
            onPressed: _save,
          ),
        ),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            // Amount
            AppCard(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Amount', style: TextStyle(color: AppColors.inkSoft, fontWeight: FontWeight.w700)),
                  TextFormField(
                    controller: _amount,
                    autofocus: !_editing,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                    style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: AppColors.ink, letterSpacing: -0.5),
                    decoration: const InputDecoration(
                      prefixText: '₹ ',
                      prefixStyle: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: AppColors.purple),
                      hintText: '0',
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 4),
                    ),
                    validator: (v) {
                      final n = double.tryParse((v ?? '').replaceAll(',', ''));
                      if (n == null || n <= 0) return 'Enter an amount greater than zero';
                      if (n > 100000000) return 'That looks too large';
                      return null;
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            LockedOwner(user: me),
            const SizedBox(height: 12),
            _splitCard(s),

            // Category
            SectionHeader('Category', trailing: _categoryError ? const Pill('Pick one', color: AppColors.danger) : null),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.32,
              children: [
                for (final c in cats)
                  _CategoryChoice(
                    category: c,
                    selected: c.id == _categoryId,
                    onTap: () => setState(() {
                      _categoryId = c.id;
                      _categoryError = false;
                    }),
                  ),
              ],
            ),

            // Details
            const SectionHeader('Details'),
            AppCard(
              child: Column(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: _pickDate,
                    child: InputDecorator(
                      decoration: const InputDecoration(labelText: 'Date', prefixIcon: Icon(Icons.event_rounded)),
                      child: Row(
                        children: [
                          Expanded(child: Text(relativeDay(_date), style: const TextStyle(fontWeight: FontWeight.w700))),
                          const Icon(Icons.edit_calendar_rounded, size: 20, color: AppColors.purple),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _description,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'What was it for?', hintText: 'e.g. False ceiling – advance', prefixIcon: Icon(Icons.notes_rounded)),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _vendor,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Paid to (vendor / person)', prefixIcon: Icon(Icons.storefront_rounded)),
                  ),
                ],
              ),
            ),

            const SectionHeader('Payment mode'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in paymentModes)
                  ChoiceChip(
                    selected: _mode == m.key,
                    onSelected: (_) => setState(() => _mode = m.key),
                    showCheckmark: false,
                    avatar: Icon(m.icon, size: 18, color: _mode == m.key ? Colors.white : AppColors.purple),
                    label: Text(m.label),
                    selectedColor: AppColors.purple,
                    labelStyle: TextStyle(fontWeight: FontWeight.w700, color: _mode == m.key ? Colors.white : AppColors.ink),
                  ),
              ],
            ),

            SectionHeader('Bills & receipts', trailing: Text('${_keptBills.length + _newBills.length}/$maxBills', style: const TextStyle(color: AppColors.inkFaint))),
            SizedBox(
              height: 104,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _AddBillTile(onTap: _addBill),
                  for (var i = 0; i < _keptBills.length; i++)
                    _BillThumb(
                      onRemove: () => setState(() => _keptBills.removeAt(i)),
                      onTap: () => openImageViewer(context, _keptBills, i),
                      child: AttachmentImage(_keptBills[i]),
                    ),
                  for (var i = 0; i < _newBills.length; i++)
                    _BillThumb(
                      onRemove: () => setState(() => _newBills.removeAt(i)),
                      child: Image.memory(_newBills[i].bytes, fit: BoxFit.cover),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            const Text('Tip: 1–3 clear photos of the bill are enough.', style: TextStyle(color: AppColors.inkFaint, fontSize: 12.5)),

            const SectionHeader('Notes (optional)'),
            TextFormField(
              controller: _notes,
              maxLines: 3,
              minLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Anything the other partners should know'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryChoice extends StatelessWidget {
  const _CategoryChoice({required this.category, required this.selected, required this.onTap});
  final ExpenseCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Color(category.color);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: selected ? c.withValues(alpha: 0.1) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: selected ? c : AppColors.line, width: selected ? 2 : 1),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CategoryIcon(iconKey: category.icon, color: category.color, size: 34),
                const SizedBox(height: 6),
                Text(
                  category.name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, height: 1.15, color: selected ? c : AppColors.ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddBillTile extends StatelessWidget {
  const _AddBillTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Material(
        color: AppColors.lavender,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            width: 96,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.purple.withValues(alpha: 0.35), width: 1.5),
            ),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_a_photo_rounded, color: AppColors.purple),
                SizedBox(height: 6),
                Text('Add photo', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.purple, fontSize: 12)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BillThumb extends StatelessWidget {
  const _BillThumb({required this.child, required this.onRemove, this.onTap});
  final Widget child;
  final VoidCallback onRemove;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Stack(
        children: [
          GestureDetector(
            onTap: onTap,
            child: ClipRRect(borderRadius: BorderRadius.circular(18), child: SizedBox(width: 96, height: 104, child: child)),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: Material(
              color: Colors.black54,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onRemove,
                child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.close_rounded, color: Colors.white, size: 16)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.buttonGradient),
            child: Icon(icon, color: Colors.white),
          ),
          const SizedBox(height: 10),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
