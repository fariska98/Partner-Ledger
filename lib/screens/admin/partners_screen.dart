import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../data/repository.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';

class PartnersScreen extends StatelessWidget {
  const PartnersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final isAdmin = s.isAdmin;

    return GradientPage(
      title: 'Partners',
      subtitle: '${s.activePartners.length} active · admin is one of the partners',
      actions: [
        if (isAdmin)
          HeaderIconButton(
            icon: Icons.person_add_alt_1_rounded,
            tooltip: 'Add partner',
            onTap: () => showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => const _AddPartnerSheet()),
          ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          for (final u in s.partners)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                onTap: isAdmin && u.id != s.me?.id
                    ? () => showModalBottomSheet<void>(context: context, builder: (_) => _PartnerSheet(user: u))
                    : null,
                child: Opacity(
                  opacity: u.active ? 1 : 0.55,
                  child: Row(
                    children: [
                      Avatar(name: u.name, id: u.id, size: 46),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(u.id == s.me?.id ? '${u.name} (you)' : u.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                            Text([u.email, if (u.phone.isNotEmpty) u.phone].join(' · '),
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.inkSoft, fontSize: 12.5)),
                            const SizedBox(height: 6),
                            Wrap(spacing: 6, runSpacing: 4, children: [
                              if (u.isAdmin) const Pill('Admin', icon: Icons.shield_rounded, color: AppColors.berry),
                              if (!u.isAdmin && u.canManageMeetings) const Pill('Meeting secretary', color: AppColors.info),
                              if (!u.active) const Pill('Disabled', icon: Icons.block_rounded, color: AppColors.danger),
                            ]),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(inrCompact(s.spentBy(u.id)), style: const TextStyle(fontWeight: FontWeight.w800)),
                          const Text('share', style: TextStyle(color: AppColors.inkFaint, fontSize: 11.5)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (isAdmin)
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text(
                'Tap a partner to disable their login or allow them to manage meetings. '
                'Records are never deleted — a disabled partner\'s expenses stay in every report.',
                style: TextStyle(color: AppColors.inkFaint, fontSize: 12.5, height: 1.4),
              ),
            ),
        ],
      ),
    );
  }
}

class _PartnerSheet extends StatefulWidget {
  const _PartnerSheet({required this.user});
  final AppUser user;

  @override
  State<_PartnerSheet> createState() => _PartnerSheetState();
}

class _PartnerSheetState extends State<_PartnerSheet> {
  late AppUser u = widget.user;

  Future<void> _apply(AppUser next) async {
    final prev = u;
    setState(() => u = next);
    try {
      await context.read<AppState>().repo.updateUser(next);
    } on AppException catch (e) {
      setState(() => u = prev);
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Avatar(name: u.name, id: u.id, size: 64),
            const SizedBox(height: 10),
            Text(u.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            Text(u.email, style: const TextStyle(color: AppColors.inkSoft)),
            const SizedBox(height: 12),
            SwitchListTile(
              title: const Text('Can sign in', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Turn off to block this login. Their records stay.'),
              value: u.active,
              onChanged: (v) => _apply(u.copyWith(active: v)),
            ),
            SwitchListTile(
              title: const Text('Manage meetings', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Schedule meetings, record minutes and action items.'),
              value: u.canManageMeetings,
              onChanged: (v) => _apply(u.copyWith(canManageMeetings: v)),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddPartnerSheet extends StatefulWidget {
  const _AddPartnerSheet();

  @override
  State<_AddPartnerSheet> createState() => _AddPartnerSheetState();
}

class _AddPartnerSheetState extends State<_AddPartnerSheet> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _meetings = false;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await context.read<AppState>().repo.createPartner(
            name: _name.text,
            email: _email.text,
            phone: _phone.text,
            password: _password.text,
            canManageMeetings: _meetings,
          );
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, '${_name.text.trim()} added. Share the email and temporary password with them.');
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
              const Text('Add partner', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              if (s.partners.length >= 6)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text('You already have 6 partners. You can still add more if the partnership grows.',
                      style: TextStyle(color: AppColors.warning, fontSize: 12.5)),
                ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.person_rounded)),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email (their login)', prefixIcon: Icon(Icons.alternate_email_rounded)),
                validator: (v) => (v ?? '').contains('@') ? null : 'Enter a valid email',
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Mobile', prefixIcon: Icon(Icons.phone_rounded)),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _password,
                decoration: const InputDecoration(
                  labelText: 'Temporary password',
                  helperText: 'They can change it with "Forgot password".',
                  prefixIcon: Icon(Icons.lock_outline_rounded),
                ),
                validator: (v) => (v ?? '').length >= 6 ? null : 'At least 6 characters',
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Can manage meetings', style: TextStyle(fontWeight: FontWeight.w700)),
                value: _meetings,
                onChanged: (v) => setState(() => _meetings = v),
              ),
              const SizedBox(height: 10),
              GradientButton(label: 'Create account', icon: Icons.person_add_alt_1_rounded, loading: _busy, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
