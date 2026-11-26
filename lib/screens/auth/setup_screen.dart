import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/repository.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';

/// One-time setup: creates the shop and the admin's own partner account.
/// Firestore rules only allow this while no shop exists yet.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _form = GlobalKey<FormState>();
  final _shop = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await context.read<AppState>().repo.setupAdmin(
            shopName: _shop.text,
            name: _name.text,
            email: _email.text,
            phone: _phone.text,
            password: _password.text,
          );
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } on AppException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String? req(String? v) => (v ?? '').trim().isEmpty ? 'Required' : null;
    return GradientPage(
      title: 'First-time setup',
      subtitle: 'Create the shop and the admin account',
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const AppCard(
              color: AppColors.lavender,
              child: Row(
                children: [
                  Icon(Icons.info_rounded, color: AppColors.purple),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'The admin is one of the six partners. You will add the other five partners from '
                      'More → Partners after this step.',
                      style: TextStyle(height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(controller: _shop, decoration: const InputDecoration(labelText: 'Shop name', prefixIcon: Icon(Icons.storefront_rounded)), validator: req),
            const SizedBox(height: 14),
            TextFormField(controller: _name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Your full name', prefixIcon: Icon(Icons.person_rounded)), validator: req),
            const SizedBox(height: 14),
            TextFormField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email (used to sign in)', prefixIcon: Icon(Icons.alternate_email_rounded)), validator: (v) => (v ?? '').contains('@') ? null : 'Enter a valid email'),
            const SizedBox(height: 14),
            TextFormField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Mobile number', prefixIcon: Icon(Icons.phone_rounded))),
            const SizedBox(height: 14),
            TextFormField(controller: _password, obscureText: true, decoration: const InputDecoration(labelText: 'Password', prefixIcon: Icon(Icons.lock_outline_rounded)), validator: (v) => (v ?? '').length >= 6 ? null : 'At least 6 characters'),
            const SizedBox(height: 26),
            GradientButton(label: 'Create shop & sign in', icon: Icons.rocket_launch_rounded, loading: _busy, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
