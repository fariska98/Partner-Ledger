import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';

class InactiveScreen extends StatelessWidget {
  const InactiveScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final noProfile = (state.me?.name ?? '').isEmpty;
    return Scaffold(
      body: PatternBackground(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.headerGradient),
                  child: const Icon(Icons.lock_person_rounded, color: Colors.white, size: 40),
                ),
                const SizedBox(height: 20),
                Text(noProfile ? 'No partner profile' : 'Account disabled',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(
                  noProfile
                      ? 'This login isn\'t linked to a partner of the shop. Ask the admin to add you.'
                      : 'The admin has disabled this account. Contact the admin if you think this is a mistake.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.inkSoft, height: 1.45),
                ),
                const SizedBox(height: 24),
                SizedBox(width: 200, child: GradientButton(label: 'Sign out', icon: Icons.logout_rounded, onPressed: state.repo.signOut)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
