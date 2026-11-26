import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/demo_repository.dart';
import '../../data/repository.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';
import 'setup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  bool _setupAvailable = false;

  AppRepository get _repo => context.read<AppState>().repo;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (_repo.isDemo) return;
      final done = await _repo.isSetupDone();
      if (mounted) setState(() => _setupAvailable = !done);
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn([String? demoId]) async {
    if (demoId == null && !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await _repo.signIn(demoId ?? _email.text, _password.text);
    } on AppException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgot() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      showSnack(context, 'Type your email above first, then tap "Forgot password".', error: true);
      return;
    }
    try {
      await _repo.sendPasswordReset(email);
      if (mounted) showSnack(context, 'Password reset link sent to $email');
    } on AppException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDemo = _repo.isDemo;
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: PatternBackground(
        child: SingleChildScrollView(
          child: Column(
            children: [
              GradientHeader(
                radius: 40,
                padding: EdgeInsets.fromLTRB(24, top + 36, 24, 56),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(26),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 30, offset: const Offset(0, 14))],
                        ),
                        child: SvgPicture.asset('assets/branding/logo.svg', width: 96, height: 96),
                      ),
                      const SizedBox(height: 18),
                      const Text('Partner Ledger',
                          style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
                      const SizedBox(height: 6),
                      Text('Every rupee, every partner, every decision —\nbefore the doors open.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.85), height: 1.4)),
                    ],
                  ),
                ),
              ),
              Transform.translate(
                offset: const Offset(0, -30),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: isDemo ? _demoCard() : _loginCard(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _loginCard() {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
      child: Form(
        key: _form,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Welcome back 👋', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text('Sign in with the account your admin created for you.', style: TextStyle(color: AppColors.inkSoft)),
              const SizedBox(height: 20),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.alternate_email_rounded)),
                validator: (v) => (v ?? '').contains('@') ? null : 'Enter your email',
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _password,
                obscureText: _obscure,
                autofillHints: const [AutofillHints.password],
                onFieldSubmitted: (_) => _signIn(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(_obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                  ),
                ),
                validator: (v) => (v ?? '').length >= 6 ? null : 'At least 6 characters',
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: _forgot, child: const Text('Forgot password?')),
              ),
              const SizedBox(height: 4),
              GradientButton(label: 'Sign in', icon: Icons.login_rounded, loading: _busy, onPressed: _signIn),
              if (_setupAvailable) ...[
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 8),
                SoftButton(
                  label: 'First-time setup (admin)',
                  icon: Icons.rocket_launch_rounded,
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SetupScreen())),
                ),
              ],
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _demoCard() {
    final users = (context.read<AppState>().repo as DemoRepository);
    return StreamBuilder<List<AppUser>>(
      stream: users.watchUsers(),
      builder: (context, snap) {
        final list = snap.data ?? const <AppUser>[];
        return AppCard(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  Expanded(child: Text('Choose a partner', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
                  Pill('Demo mode', icon: Icons.science_rounded, color: AppColors.goldDeep),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Firebase isn\'t connected yet, so this is a sample shop with sample data. '
                'Sign in as anyone to see what they can and can\'t do. Changes reset when the app restarts.',
                style: TextStyle(color: AppColors.inkSoft, height: 1.4),
              ),
              const SizedBox(height: 14),
              for (final u in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: _busy ? null : () => _signIn(u.id),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        child: Row(
                          children: [
                            Avatar(name: u.name, id: u.id, size: 40),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(u.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                  Text(u.email, style: const TextStyle(color: AppColors.inkFaint, fontSize: 12)),
                                ],
                              ),
                            ),
                            if (u.isAdmin) const Pill('Admin', icon: Icons.shield_rounded, color: AppColors.berry),
                            if (!u.isAdmin && u.canManageMeetings) const Pill('Secretary', color: AppColors.info),
                            const SizedBox(width: 6),
                            const Icon(Icons.chevron_right_rounded, color: AppColors.inkFaint),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
