import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/inactive_screen.dart';
import 'screens/home/home_shell.dart';
import 'state/app_state.dart';
import 'widgets/ui.dart';

class PartnerLedgerApp extends StatelessWidget {
  const PartnerLedgerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Partner Ledger',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const _AuthGate(),
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  SessionStatus? _last;

  @override
  Widget build(BuildContext context) {
    final status = context.select<AppState, SessionStatus>((s) => s.status);
    // Session ended (sign-out, or account disabled): close any pages opened on
    // top of home (expense detail, forms…) so they don't cover the login screen.
    // Only on leaving signedIn, so the first-time setup page isn't closed mid-setup.
    if (_last == SessionStatus.signedIn && status != SessionStatus.signedIn) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      });
    }
    _last = status;
    final child = switch (status) {
      SessionStatus.loading => const Scaffold(body: PatternBackground(child: LoadingView())),
      SessionStatus.signedOut => const LoginScreen(),
      SessionStatus.inactive => const InactiveScreen(),
      SessionStatus.signedIn => const HomeShell(),
    };
    return AnimatedSwitcher(duration: const Duration(milliseconds: 350), child: KeyedSubtree(key: ValueKey(status), child: child));
  }
}
