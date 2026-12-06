import 'package:exp_tracker/data/demo_repository.dart';
import 'package:exp_tracker/models/models.dart';
import 'package:exp_tracker/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DemoRepository repo;
  late AppState s;

  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

  setUp(() async {
    repo = DemoRepository();
    s = AppState(repo);
    await repo.signIn('u3', '');
    await settle();
  });

  ExpenseDraft draft(double amount, DateTime date, {List<String> split = const []}) => ExpenseDraft(
        amount: amount,
        date: date,
        categoryId: 'c0',
        categoryName: 'Shop',
        splitWith: [...split],
        splitNames: [for (final id in split) id],
      );

  test('own-pocket bill before opening adds to the payer\'s capital', () async {
    await repo.updateOpeningDate(DateTime(2027, 1, 1));
    await settle();
    final before = s.capitalOf('u3');
    final total = s.totalCapital;
    await repo.addExpense(draft(5000, DateTime(2026, 12, 1)), const []);
    await settle();
    expect(s.capitalOf('u3'), before + 5000);
    expect(s.totalCapital, total + 5000);
    expect(s.contributedBy('u3'), s.capitalOf('u3') - s.capitalFromExpenses('u3'));
  });

  test('bills on or after the opening day are not capital', () async {
    await repo.updateOpeningDate(DateTime(2026, 12, 1));
    await settle();
    final before = s.capitalOf('u3');
    await repo.addExpense(draft(7000, DateTime(2026, 12, 1)), const []);
    await settle();
    expect(s.capitalOf('u3'), before);
  });

  test('a pre-opening split bill adds an equal share to each partner\'s capital', () async {
    await repo.updateOpeningDate(null);
    await settle();
    final before = {for (final id in ['u1', 'u2', 'u3', 'u4']) id: s.capitalOf(id)};
    final total = s.totalCapital;
    await repo.addExpense(draft(6000, DateTime(2026, 11, 1), split: ['u1', 'u2', 'u3']), const []);
    await settle();
    for (final id in ['u1', 'u2', 'u3']) {
      expect(s.capitalOf(id), before[id]! + 2000);
    }
    expect(s.capitalOf('u4'), before['u4']);
    expect(s.totalCapital, total + 6000);
  });

  test('without an opening date every own-pocket bill counts', () async {
    await repo.updateOpeningDate(null);
    await settle();
    final before = s.capitalOf('u3');
    await repo.addExpense(draft(1000, DateTime.now()), const []);
    await settle();
    expect(s.capitalOf('u3'), before + 1000);
  });
}
