import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../data/repository.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';
import '../admin/audit_screen.dart';
import '../admin/categories_screen.dart';
import '../admin/partners_screen.dart';
import '../contributions/contributions_screen.dart';
import '../reports/reports_screen.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final me = s.me;
    if (me == null) return const SizedBox.shrink(); // signed out mid-frame
    void push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

    return PatternBackground(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          GradientHeader(
            child: Column(
              children: [
                const SizedBox(height: 8),
                Avatar(name: me.name, id: me.id, size: 76, ring: true),
                const SizedBox(height: 12),
                Text(me.name, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(me.email, style: TextStyle(color: Colors.white.withValues(alpha: 0.8))),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    Pill(me.isAdmin ? 'Partner · Admin' : 'Partner', icon: Icons.verified_rounded, color: AppColors.gold, solid: true),
                    if (!me.isAdmin && me.canManageMeetings) const Pill('Meeting secretary', color: AppColors.info, solid: true),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _Stat(label: 'Your share', value: inrCompact(s.spentBy(me.id))),
                    _Stat(label: 'Your capital', value: inrCompact(s.capitalOf(me.id))),
                    _Stat(label: 'Your entries', value: '${s.activeExpenses.where((e) => e.paidBy == me.id).length}'),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader('Money'),
                _Menu(children: [
                  _Item(Icons.savings_rounded, 'Capital contributions', 'What each partner invested', AppColors.goldDeep,
                      () => push(const ContributionsScreen())),
                  _Item(Icons.insights_rounded, 'Reports', 'Totals, partner-wise, category-wise', AppColors.info, () => push(const ReportsScreen())),
                ]),
                const SectionHeader('Shop'),
                _Menu(children: [
                  _Item(Icons.groups_rounded, 'Partners', me.isAdmin ? 'Add, disable, set permissions' : 'Who\'s in the team',
                      AppColors.purple, () => push(const PartnersScreen())),
                  if (me.isAdmin)
                    _Item(Icons.category_rounded, 'Categories', 'Add, rename or disable', AppColors.berry, () => push(const CategoriesScreen())),
                  _Item(Icons.manage_history_rounded, 'Activity log', 'Who added, edited or cancelled what', AppColors.success,
                      () => push(const AuditScreen())),
                  if (me.isAdmin)
                    _Item(Icons.storefront_rounded, 'Shop name', s.config.shopName, AppColors.inkSoft, () => _renameShop(context)),
                  if (me.isAdmin)
                    _Item(
                      Icons.celebration_rounded,
                      'Opening date',
                      s.config.openingDate == null
                          ? 'Not set · all bills paid count as capital'
                          : '${fmtDate(s.config.openingDate!)} · earlier bills count as capital',
                      AppColors.goldDeep,
                      () => _setOpeningDate(context),
                    ),
                ]),
                const SectionHeader('Account'),
                _Menu(children: [
                  _Item(Icons.person_rounded, 'My profile', 'Name and phone', AppColors.purple, () => _editProfile(context)),
                  _Item(Icons.logout_rounded, 'Sign out', s.repo.isDemo ? 'Switch to another partner' : 'See you soon', AppColors.danger,
                      () => s.repo.signOut()),
                ]),
                const SizedBox(height: 20),
                Center(
                  child: Text(
                    'Partner Ledger 1.2${s.repo.isDemo ? ' · Demo mode' : ''}',
                    style: const TextStyle(color: AppColors.inkFaint, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _renameShop(BuildContext context) async {
    final s = context.read<AppState>();
    final ctrl = TextEditingController(text: s.config.shopName);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Shop name', style: TextStyle(fontWeight: FontWeight.w800)),
        content: TextField(controller: ctrl, autofocus: true, textCapitalization: TextCapitalization.words),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    try {
      await s.repo.updateShopName(name);
    } on AppException catch (e) {
      if (context.mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _setOpeningDate(BuildContext context) async {
    final s = context.read<AppState>();
    final current = s.config.openingDate;
    if (current != null) {
      final action = await showModalBottomSheet<String>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.edit_calendar_rounded),
                title: const Text('Change opening date'),
                onTap: () => Navigator.pop(ctx, 'change'),
              ),
              ListTile(
                leading: const Icon(Icons.event_busy_rounded, color: AppColors.danger),
                title: const Text('Clear opening date'),
                subtitle: const Text('All bills paid will count as capital again'),
                onTap: () => Navigator.pop(ctx, 'clear'),
              ),
            ],
          ),
        ),
      );
      if (action == null || !context.mounted) return;
      if (action == 'clear') {
        try {
          await s.repo.updateOpeningDate(null);
        } on AppException catch (e) {
          if (context.mounted) showSnack(context, e.message, error: true);
        }
        return;
      }
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 730)),
      helpText: 'Day the shop opened',
    );
    if (picked == null) return;
    try {
      await s.repo.updateOpeningDate(DateTime(picked.year, picked.month, picked.day));
      if (context.mounted) showSnack(context, 'Bills paid before ${fmtDate(picked)} now count as capital');
    } on AppException catch (e) {
      if (context.mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _editProfile(BuildContext context) async {
    final s = context.read<AppState>();
    final name = TextEditingController(text: s.me?.name ?? "");
    final phone = TextEditingController(text: s.me?.phone ?? "");
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(ctx).bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('My profile', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.person_rounded))),
            const SizedBox(height: 12),
            TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Mobile', prefixIcon: Icon(Icons.phone_rounded))),
            const SizedBox(height: 20),
            GradientButton(
              label: 'Save',
              icon: Icons.check_rounded,
              onPressed: () async {
                if (name.text.trim().isEmpty) return;
                try {
                  await s.repo.updateMyProfile(name: name.text, phone: phone.text);
                  if (ctx.mounted) Navigator.pop(ctx);
                } on AppException catch (e) {
                  if (ctx.mounted) showSnack(ctx, e.message, error: true);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(16)),
        child: Column(
          children: [
            FittedBox(child: Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16))),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 11.5)),
          ],
        ),
      ),
    );
  }
}

class _Menu extends StatelessWidget {
  const _Menu({required this.children});
  final List<_Item> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1) const Divider(indent: 68, height: 1),
          ],
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item(this.icon, this.title, this.subtitle, this.color, this.onTap);
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
        child: Icon(icon, color: color),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.inkSoft, fontSize: 12.5)),
      trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.inkFaint),
    );
  }
}
