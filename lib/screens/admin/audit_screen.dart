import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';

/// Who created, edited or cancelled what — read-only for everyone.
class AuditScreen extends StatelessWidget {
  const AuditScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = context.read<AppState>().repo;
    return GradientPage(
      title: 'Activity log',
      subtitle: 'Read-only · entries can\'t be edited or deleted',
      body: StreamBuilder<List<AuditEntry>>(
        stream: repo.watchAudit(),
        builder: (context, snap) {
          if (!snap.hasData) return const LoadingView();
          final items = snap.data!;
          if (items.isEmpty) {
            return const SingleChildScrollView(
              child: EmptyState(art: Illustration.tasks, title: 'No activity yet', message: 'Every change anyone makes will be listed here.'),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
            itemCount: items.length,
            itemBuilder: (_, i) {
              final a = items[i];
              final (icon, color) = switch (a.action) {
                'create' => (Icons.add_circle_rounded, AppColors.success),
                'cancel' => (Icons.block_rounded, AppColors.danger),
                'delete' => (Icons.delete_rounded, AppColors.danger),
                'setup' => (Icons.rocket_launch_rounded, AppColors.berry),
                _ => (Icons.edit_rounded, AppColors.info),
              };
              final showDay = i == 0 || dayOnly(items[i - 1].at) != dayOnly(a.at);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showDay)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                      child: Text(relativeDay(a.at), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.inkSoft, fontSize: 13)),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                            child: Icon(icon, color: color, size: 19),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(a.summary, style: const TextStyle(fontWeight: FontWeight.w600, height: 1.35)),
                                const SizedBox(height: 4),
                                Text('${a.actorName} · ${fmtTime(a.at)} · ${a.entity}',
                                    style: const TextStyle(color: AppColors.inkFaint, fontSize: 12)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
