import 'package:exp_tracker/data/demo_repository.dart';
import 'package:exp_tracker/data/repository.dart';
import 'package:exp_tracker/models/models.dart';
import 'package:exp_tracker/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Demo repository rules', () {
    late DemoRepository repo;
    setUp(() => repo = DemoRepository());

    Future<AppState> signedInAs(String id) async {
      final state = AppState(repo);
      await repo.signIn(id, '');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return state;
    }

    test('new expense is owned by the signed-in partner and counted immediately', () async {
      final s = await signedInAs('u3');
      final before = s.totalExpense;
      await repo.addExpense(
        ExpenseDraft(amount: 1234, date: DateTime.now(), categoryId: 'c0', categoryName: 'Shop'),
        const [],
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(s.totalExpense, before + 1234);
      expect(s.expenses.first.paidBy, 'u3');
    });

    test('a partner cannot edit someone else\'s expense', () async {
      final s = await signedInAs('u3');
      final other = s.expenses.firstWhere((e) => e.paidBy != 'u3' && e.isActive);
      expect(
        () => repo.updateExpense(other, other.toDraft()..amount = 1, keptBillUrls: const [], newBills: const []),
        throwsA(isA<AppException>()),
      );
    });

    test('cancelled expenses are excluded from totals and keep history', () async {
      final s = await signedInAs('u1'); // admin
      final target = s.activeExpenses.first;
      final before = s.totalExpense;
      await repo.cancelExpense(target, 'duplicate');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(s.totalExpense, before - target.amount);
      final history = await repo.watchExpenseHistory(target.id).first;
      expect(history.first.action, 'cancelled');
    });

    test('capital contributions are separate from expenses', () async {
      final s = await signedInAs('u1');
      final exp = s.totalExpense;
      await repo.addContribution(
        ContributionDraft(partnerId: 'u2', partnerName: 'Riyas', amount: 5000, date: DateTime.now()),
        null,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(s.totalExpense, exp);
      expect(s.contributedBy('u2'), 205000);
    });

    test('only the admin can record contributions', () async {
      await signedInAs('u4');
      expect(
        () => repo.addContribution(ContributionDraft(partnerId: 'u4', partnerName: 'x', amount: 1, date: DateTime.now()), null),
        throwsA(isA<AppException>()),
      );
    });
  });
}
