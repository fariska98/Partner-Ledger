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

/// Capital each partner has put into the business. Kept separate from
/// expenses: money a partner spent on a bill is NOT capital (FRD §11).
class ContributionsScreen extends StatelessWidget {
  const ContributionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final list = s.contributions;

    void add() => showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => const _ContributionSheet());

    return GradientPage(
      title: 'Capital contributions',
      subtitle: 'Total ${inr(s.totalCapital)} from ${s.partners.where((p) => s.capitalOf(p.id) > 0).length} partners',
      actions: [if (s.isAdmin) HeaderIconButton(icon: Icons.add_rounded, tooltip: 'Record contribution', onTap: add)],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          AppCard(
            child: Column(
              children: [
                for (final p in s.partners)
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
                                  Expanded(child: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700))),
                                  Text(inr(s.capitalOf(p.id)), style: const TextStyle(fontWeight: FontWeight.w800)),
                                ],
                              ),
                              if (s.capitalFromExpenses(p.id) > 0)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    '${inr(s.contributedBy(p.id))} direct + ${inr(s.capitalFromExpenses(p.id))} from expenses',
                                    style: const TextStyle(color: AppColors.inkFaint, fontSize: 12),
                                  ),
                                ),
                              const SizedBox(height: 6),
                              SoftBar(
                                value: s.totalCapital == 0 ? 0 : s.capitalOf(p.id) / s.totalCapital,
                                color: AppColors.goldDeep,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 42,
                          child: Text(
                            s.totalCapital == 0 ? '0%' : '${(s.capitalOf(p.id) / s.totalCapital * 100).toStringAsFixed(0)}%',
                            textAlign: TextAlign.right,
                            style: const TextStyle(color: AppColors.inkFaint, fontWeight: FontWeight.w700, fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
            child: Text(
              'Capital = money handed in directly + each partner\'s share of expenses '
              '${s.config.openingDate == null ? 'before the shop opens (opening date not set yet)' : 'before ${fmtDate(s.config.openingDate!)} (opening day)'}: '
              'bills paid alone go to the payer, split bills are shared equally. '
              'Don\'t record pooled money here as well — it would count twice.',
              style: const TextStyle(color: AppColors.inkFaint, fontSize: 12.5, height: 1.4),
            ),
          ),
          const SectionHeader('Direct contributions'),
          if (list.isEmpty)
            EmptyState(
              art: Illustration.contributions,
              title: 'No capital recorded yet',
              message: s.isAdmin
                  ? 'Record the money each partner has invested in the business.'
                  : 'The admin records each partner\'s investment here.',
              actionLabel: s.isAdmin ? 'Record contribution' : null,
              onAction: add,
              compact: true,
            )
          else
            for (final c in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  padding: const EdgeInsets.all(12),
                  onTap: () => showModalBottomSheet<void>(context: context, builder: (_) => _ContributionDetail(c: c)),
                  child: Opacity(
                    opacity: c.isActive ? 1 : 0.55,
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(gradient: AppColors.goldGradient, borderRadius: BorderRadius.circular(15)),
                          child: const Icon(Icons.savings_rounded, color: Colors.white),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.partnerName, style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text('${fmtDate(c.date)} · ${paymentLabel(c.mode)}${c.reference.isNotEmpty ? ' · ${c.reference}' : ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: AppColors.inkSoft, fontSize: 12.5)),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(inr(c.amount),
                                style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15.5,
                                    color: c.isActive ? AppColors.success : AppColors.inkFaint,
                                    decoration: c.isActive ? null : TextDecoration.lineThrough)),
                            if (!c.isActive) const Pill('Cancelled', color: AppColors.danger),
                            if (c.isActive && c.attachmentUrl.isNotEmpty)
                              const Icon(Icons.attach_file_rounded, size: 15, color: AppColors.inkFaint),
                          ],
                        ),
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

class _ContributionDetail extends StatelessWidget {
  const _ContributionDetail({required this.c});
  final Contribution c;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(inr(c.amount), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
            Text('Capital from ${c.partnerName}', style: const TextStyle(color: AppColors.inkSoft)),
            const SizedBox(height: 10),
            InfoRow(icon: Icons.event_rounded, label: 'Date', value: fmtDay(c.date)),
            InfoRow(icon: paymentModeFor(c.mode).icon, label: 'Mode', value: paymentLabel(c.mode)),
            InfoRow(icon: Icons.tag_rounded, label: 'Reference / transaction ID', value: c.reference),
            if (c.notes.isNotEmpty) InfoRow(icon: Icons.notes_rounded, label: 'Notes', value: c.notes),
            InfoRow(icon: Icons.verified_user_rounded, label: 'Recorded by', value: '${c.createdByName} · ${fmtDateTime(c.createdAt)}'),
            if (!c.isActive) InfoRow(icon: Icons.block_rounded, label: 'Cancelled', value: c.cancelReason),
            if (c.attachmentUrl.isNotEmpty) ...[
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => openImageViewer(context, [c.attachmentUrl], 0),
                child: ClipRRect(borderRadius: BorderRadius.circular(16), child: SizedBox(height: 160, child: AttachmentImage(c.attachmentUrl))),
              ),
            ],
            if (s.isAdmin && c.isActive) ...[
              const SizedBox(height: 16),
              SoftButton(
                label: 'Cancel this entry',
                icon: Icons.block_rounded,
                color: AppColors.danger,
                onPressed: () async {
                  final reason = await askReason(context, title: 'Cancel contribution?', hint: 'Reason', confirm: 'Cancel entry');
                  if (reason == null) return;
                  try {
                    await s.repo.cancelContribution(c, reason);
                    if (context.mounted) Navigator.pop(context);
                  } on AppException catch (e) {
                    if (context.mounted) showSnack(context, e.message, error: true);
                  }
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ContributionSheet extends StatefulWidget {
  const _ContributionSheet();

  @override
  State<_ContributionSheet> createState() => _ContributionSheetState();
}

class _ContributionSheetState extends State<_ContributionSheet> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _reference = TextEditingController();
  final _notes = TextEditingController();
  String? _partner;
  DateTime _date = DateTime.now();
  String _mode = 'bank';
  PickedImage? _attachment;
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final s = context.read<AppState>();
    final p = s.userById(_partner!)!;
    setState(() => _busy = true);
    try {
      await s.repo.addContribution(
        ContributionDraft(
          partnerId: p.id,
          partnerName: p.name,
          amount: double.parse(_amount.text),
          date: DateTime(_date.year, _date.month, _date.day, 12),
          mode: _mode,
          reference: _reference.text,
          notes: _notes.text,
        ),
        _attachment,
      );
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, 'Contribution recorded');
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
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Record capital contribution', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _partner,
                decoration: const InputDecoration(labelText: 'Partner', prefixIcon: Icon(Icons.person_rounded)),
                items: [for (final u in s.partners) DropdownMenuItem(value: u.id, child: Text(u.name))],
                onChanged: (v) => setState(() => _partner = v),
                validator: (v) => v == null ? 'Choose the partner' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                decoration: const InputDecoration(labelText: 'Amount', prefixText: '₹ ', prefixIcon: Icon(Icons.currency_rupee_rounded)),
                validator: (v) => (double.tryParse(v ?? '') ?? 0) > 0 ? null : 'Enter an amount greater than zero',
              ),
              const SizedBox(height: 12),
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () async {
                  final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime.now());
                  if (d != null) setState(() => _date = d);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Date received', prefixIcon: Icon(Icons.event_rounded)),
                  child: Text(fmtDay(_date), style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final m in paymentModes)
                  ChoiceChip(
                    label: Text(m.label),
                    selected: _mode == m.key,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _mode = m.key),
                  ),
              ]),
              const SizedBox(height: 12),
              TextFormField(
                controller: _reference,
                decoration: const InputDecoration(labelText: 'Reference / transaction ID', prefixIcon: Icon(Icons.tag_rounded)),
              ),
              const SizedBox(height: 12),
              TextFormField(controller: _notes, decoration: const InputDecoration(labelText: 'Notes (optional)', prefixIcon: Icon(Icons.notes_rounded))),
              const SizedBox(height: 12),
              SoftButton(
                label: _attachment == null ? 'Attach receipt (optional)' : 'Receipt attached ✓',
                icon: Icons.attach_file_rounded,
                onPressed: () async {
                  try {
                    final f = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 70, maxWidth: 1600);
                    if (f != null) {
                      final bytes = await f.readAsBytes();
                      setState(() => _attachment = PickedImage(bytes, f.name));
                    }
                  } catch (_) {
                    if (context.mounted) showSnack(context, 'Could not open the photo.', error: true);
                  }
                },
              ),
              const SizedBox(height: 20),
              GradientButton(label: 'Save', icon: Icons.check_rounded, loading: _busy, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
