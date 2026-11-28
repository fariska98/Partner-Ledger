import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../screens/expenses/expense_detail_screen.dart';
import '../state/app_state.dart';
import 'ui.dart';

class ExpenseTile extends StatelessWidget {
  const ExpenseTile({super.key, required this.expense, this.showDate = false});
  final Expense expense;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final cat = state.categoryById(expense.categoryId);
    final cancelled = !expense.isActive;
    final mine = expense.paidBy == state.me?.id;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(12),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => ExpenseDetailScreen(expenseId: expense.id)),
        ),
        child: Opacity(
          opacity: cancelled ? 0.55 : 1,
          child: Row(
            children: [
              CategoryIcon(iconKey: cat?.icon ?? 'other', color: cat?.color ?? 0xFF64748B),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      expense.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        decoration: cancelled ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Avatar(name: expense.paidByName, id: expense.paidBy, size: 18),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${mine ? 'You' : firstName(expense.paidByName)} · ${showDate ? fmtDateShort(expense.date) : expense.categoryName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppColors.inkSoft, fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    inr(expense.amount),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15.5,
                      color: cancelled ? AppColors.inkFaint : AppColors.ink,
                      decoration: cancelled ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (cancelled) const Pill('Cancelled', color: AppColors.danger),
                      if (!cancelled && expense.isSplit) Pill('÷${expense.splitWith.length}', icon: Icons.call_split_rounded),
                      if (!cancelled && expense.editCount > 0)
                        const Padding(
                          padding: EdgeInsets.only(left: 4),
                          child: Icon(Icons.history_rounded, size: 15, color: AppColors.inkFaint),
                        ),
                      if (expense.billUrls.isNotEmpty)
                        const Padding(
                          padding: EdgeInsets.only(left: 4),
                          child: Icon(Icons.attach_file_rounded, size: 15, color: AppColors.inkFaint),
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
