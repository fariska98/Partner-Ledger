import 'package:exp_tracker/data/repository.dart';
import 'package:exp_tracker/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

Expense _expense({required double amount, String paidBy = 'a', List<String> split = const []}) => Expense.fromMap('x1', {
      'amount': amount,
      'paidBy': paidBy,
      'paidByName': 'A',
      'categoryId': 'c',
      'splitWith': split,
      'splitNames': [for (final id in split) id.toUpperCase()],
    });

void main() {
  test('unsplit expense is borne entirely by the payer', () {
    final e = _expense(amount: 900);
    expect(e.isSplit, isFalse);
    expect(e.shareOf('a'), 900);
    expect(e.shareOf('b'), 0);
  });

  test('pooled 1,00,000 example: split equally among 6 partners', () {
    final ids = ['a', 'b', 'c', 'd', 'e', 'f'];
    final e = _expense(amount: 60000, split: ids);
    expect(e.isSplit, isTrue);
    for (final id in ids) {
      expect(e.shareOf(id), 10000);
    }
    expect(e.shareOf('z'), 0);
    expect(ids.fold<double>(0, (s, id) => s + e.shareOf(id)), 60000);
  });

  test('split among 3 that excludes the payer', () {
    final e = _expense(amount: 3000, split: ['b', 'c', 'd']);
    expect(e.shareOf('a'), 0);
    expect(e.shareOf('b'), 1000);
    expect(e.involves('a'), isTrue);
    expect(e.involves('c'), isTrue);
    expect(e.involves('z'), isFalse);
  });

  test('draft round-trips split fields and edit trail records a split change', () {
    final before = _expense(amount: 1200);
    final draft = before.toDraft()
      ..splitWith = ['a', 'b']
      ..splitNames = ['A', 'B'];
    expect(draft.toMap()['splitWith'], ['a', 'b']);
    final changes = diffExpense(before, draft, 0, 0);
    expect(changes['Split'], ['Not split', 'Equally among 2: A, B']);
  });
}
