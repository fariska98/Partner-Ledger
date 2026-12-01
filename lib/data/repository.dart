import '../models/models.dart';

/// Thrown for problems the user can act on (wrong password, permission, …).
class AppException implements Exception {
  AppException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Everything the UI needs from the backend.
///
/// Ownership is enforced here (and, for Firebase, again in the security rules):
/// an expense's `paidBy` / `createdBy` always come from the signed-in user and
/// are never accepted from the UI.
abstract class AppRepository {
  bool get isDemo;

  /// The signed-in partner's profile, or null when signed out.
  Stream<AppUser?> watchSession();

  // ── Auth ──────────────────────────────────────────────
  Future<bool> isSetupDone();
  Future<void> setupAdmin({
    required String shopName,
    required String name,
    required String email,
    required String phone,
    required String password,
  });
  Future<void> signIn(String email, String password);
  Future<void> signOut();
  Future<void> sendPasswordReset(String email);

  // ── Shop & partners ───────────────────────────────────
  Stream<AppConfig> watchConfig();
  Future<void> updateShopName(String name);

  /// Admin sets (or clears, with null) the shop's opening day. Expenses dated
  /// before it, paid by a partner alone, count as that partner's capital.
  Future<void> updateOpeningDate(DateTime? date);
  Stream<List<AppUser>> watchUsers();
  Future<void> createPartner({
    required String name,
    required String email,
    required String phone,
    required String password,
    required bool canManageMeetings,
  });
  Future<void> updateUser(AppUser user);
  Future<void> updateMyProfile({required String name, required String phone});

  // ── Categories ────────────────────────────────────────
  Stream<List<ExpenseCategory>> watchCategories();
  Future<void> saveCategory(ExpenseCategory category);

  // ── Expenses ──────────────────────────────────────────
  Stream<List<Expense>> watchExpenses();
  Future<void> addExpense(ExpenseDraft draft, List<PickedImage> bills);
  Future<void> updateExpense(
    Expense original,
    ExpenseDraft draft, {
    required List<String> keptBillUrls,
    required List<PickedImage> newBills,
  });
  Future<void> cancelExpense(Expense expense, String reason);
  Stream<List<HistoryEntry>> watchExpenseHistory(String expenseId);

  // ── Capital contributions ─────────────────────────────
  Stream<List<Contribution>> watchContributions();
  Future<void> addContribution(ContributionDraft draft, PickedImage? attachment);
  Future<void> cancelContribution(Contribution c, String reason);

  // ── Meetings ──────────────────────────────────────────
  Stream<List<Meeting>> watchMeetings();
  Future<String> saveMeeting(Meeting meeting);
  Stream<List<ActionItem>> watchActions(String meetingId);
  Future<void> saveAction(String meetingId, ActionItem item);
  Future<void> deleteAction(String meetingId, ActionItem item);
  Future<void> setActionStatus(String meetingId, ActionItem item, ActionStatus status);

  // ── Audit ─────────────────────────────────────────────
  Stream<List<AuditEntry>> watchAudit();
}

/// Human-readable field diff used for the expense edit trail.
Map<String, List<String>> diffExpense(Expense before, ExpenseDraft after, int billsBefore, int billsAfter) {
  final changes = <String, List<String>>{};
  void cmp(String label, Object a, Object b) {
    if ('$a' != '$b') changes[label] = ['$a', '$b'];
  }

  cmp('Amount', before.amount.toStringAsFixed(2), after.amount.toStringAsFixed(2));
  cmp('Date', _d(before.date), _d(after.date));
  cmp('Category', before.categoryName, after.categoryName);
  cmp('Description', before.description, after.description);
  cmp('Vendor', before.vendor, after.vendor);
  cmp('Payment mode', before.paymentMode, after.paymentMode);
  cmp('Notes', before.notes, after.notes);
  if (([...before.splitWith]..sort()).join(',') != ([...after.splitWith]..sort()).join(',')) {
    changes['Split'] = [splitLabel(before.splitNames), splitLabel(after.splitNames)];
  }
  cmp('Bills', billsBefore, billsAfter);
  return changes;
}

String splitLabel(List<String> names) =>
    names.isEmpty ? 'Not split' : 'Equally among ${names.length}: ${names.join(', ')}';

String _d(DateTime d) => '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';

String expenseCode(DateTime at, String id) {
  final y = (at.year % 100).toString().padLeft(2, '0');
  final m = at.month.toString().padLeft(2, '0');
  final d = at.day.toString().padLeft(2, '0');
  final tail = id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
  return 'EXP-$y$m$d-${tail.substring(0, tail.length.clamp(0, 4))}';
}
