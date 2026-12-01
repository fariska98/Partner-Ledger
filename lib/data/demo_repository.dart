import 'dart:async';
import 'dart:typed_data';

import '../core/catalog.dart';
import '../models/models.dart';
import 'repository.dart';

/// A value that can be watched as a stream, replaying the latest value to new listeners.
class _Live<T> {
  _Live(this._value);
  T _value;
  final _ctrl = StreamController<T>.broadcast();
  T get value => _value;
  set value(T v) {
    _value = v;
    _ctrl.add(v);
  }

  Stream<T> get stream async* {
    yield _value;
    yield* _ctrl.stream;
  }
}

/// Bytes of images "uploaded" in demo mode, keyed by their demo:// url.
class DemoImages {
  static final Map<String, Uint8List> store = {};
}

/// In-memory backend so the app can be explored without a Firebase project.
/// Data resets when the app restarts. Pick any partner on the login screen.
class DemoRepository implements AppRepository {
  DemoRepository() {
    _seed();
  }

  @override
  bool get isDemo => true;

  final _session = _Live<AppUser?>(null);
  final _config = _Live(const AppConfig(shopName: 'Aanya Ladies Wear', adminUid: 'u1'));
  final _users = _Live<List<AppUser>>([]);
  final _categories = _Live<List<ExpenseCategory>>([]);
  final _expenses = _Live<List<Expense>>([]);
  final _contributions = _Live<List<Contribution>>([]);
  final _meetings = _Live<List<Meeting>>([]);
  final _audit = _Live<List<AuditEntry>>([]);
  final Map<String, _Live<List<HistoryEntry>>> _history = {};
  final Map<String, _Live<List<ActionItem>>> _actions = {};
  int _seq = 100;

  String _id(String p) => '$p${_seq++}';
  AppUser get _me {
    final me = _session.value;
    if (me == null) throw AppException('Please sign in again.');
    return me;
  }

  _Live<List<HistoryEntry>> _hist(String id) => _history.putIfAbsent(id, () => _Live([]));
  _Live<List<ActionItem>> _acts(String id) => _actions.putIfAbsent(id, () => _Live([]));

  Future<void> _delay() => Future.delayed(const Duration(milliseconds: 350));

  void _log(String action, String entity, String summary) {
    _audit.value = [
      AuditEntry(id: _id('a'), action: action, entity: entity, summary: summary, actorName: _me.name, at: DateTime.now()),
      ..._audit.value,
    ];
  }

  List<String> _store(List<PickedImage> images) => images.map((i) {
        final url = 'demo://${_seq++}';
        DemoImages.store[url] = i.bytes;
        return url;
      }).toList();

  void _sortExpenses(List<Expense> list) => list.sort((a, b) => b.date.compareTo(a.date));

  // ── session & auth ───────────────────────────────────

  @override
  Stream<AppUser?> watchSession() => _session.stream;

  @override
  Future<bool> isSetupDone() async => true;

  @override
  Future<void> setupAdmin({
    required String shopName,
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {}

  /// In demo mode the "email" is the partner id picked on the login screen.
  @override
  Future<void> signIn(String email, String password) async {
    await _delay();
    final user = _users.value.where((u) => u.id == email || u.email == email).firstOrNull;
    if (user == null) throw AppException('No such partner.');
    if (!user.active) throw AppException('This account has been disabled by the admin.');
    _session.value = user;
  }

  @override
  Future<void> signOut() async => _session.value = null;

  @override
  Future<void> sendPasswordReset(String email) async {
    await _delay();
  }

  // ── shop & partners ──────────────────────────────────

  @override
  Stream<AppConfig> watchConfig() => _config.stream;

  @override
  Future<void> updateShopName(String name) async {
    _config.value = _config.value.copyWith(shopName: name.trim());
    _log('update', 'shop', 'Renamed shop to "${name.trim()}"');
  }

  @override
  Future<void> updateOpeningDate(DateTime? date) async {
    _config.value = _config.value.copyWith(openingDate: date, clearOpeningDate: date == null);
    _log('update', 'shop', date == null ? 'Cleared the shop opening date' : 'Set shop opening date');
  }

  @override
  Stream<List<AppUser>> watchUsers() => _users.stream;

  @override
  Future<void> createPartner({
    required String name,
    required String email,
    required String phone,
    required String password,
    required bool canManageMeetings,
  }) async {
    await _delay();
    if (!_me.isAdmin) throw AppException('Only the admin can add partners.');
    if (_users.value.any((u) => u.email.toLowerCase() == email.trim().toLowerCase())) {
      throw AppException('An account with this email already exists.');
    }
    _users.value = [
      ..._users.value,
      AppUser(
        id: _id('u'),
        name: name.trim(),
        email: email.trim(),
        phone: phone.trim(),
        canManageMeetings: canManageMeetings,
        createdAt: DateTime.now(),
      ),
    ];
    _log('create', 'partner', 'Added partner ${name.trim()}');
  }

  @override
  Future<void> updateUser(AppUser user) async {
    await _delay();
    _users.value = [for (final u in _users.value) u.id == user.id ? user : u];
    if (_session.value?.id == user.id) _session.value = user;
    _log('update', 'partner',
        'Updated ${user.name}: ${user.active ? 'active' : 'disabled'}, meetings ${user.canManageMeetings ? 'allowed' : 'view only'}');
  }

  @override
  Future<void> updateMyProfile({required String name, required String phone}) async {
    final me = _me.copyWith(name: name.trim(), phone: phone.trim());
    _users.value = [for (final u in _users.value) u.id == me.id ? me : u];
    _session.value = me;
  }

  // ── categories ───────────────────────────────────────

  @override
  Stream<List<ExpenseCategory>> watchCategories() => _categories.stream;

  @override
  Future<void> saveCategory(ExpenseCategory c) async {
    await _delay();
    if (c.id.isEmpty) {
      _categories.value = [
        ..._categories.value,
        ExpenseCategory(id: _id('c'), name: c.name, icon: c.icon, color: c.color, hint: c.hint, order: _seq),
      ];
      _log('create', 'category', 'Added category "${c.name}"');
    } else {
      _categories.value = [for (final x in _categories.value) x.id == c.id ? c : x];
      _log('update', 'category', 'Updated category "${c.name}"${c.active ? '' : ' (disabled)'}');
    }
  }

  // ── expenses ─────────────────────────────────────────

  @override
  Stream<List<Expense>> watchExpenses() => _expenses.stream;

  Expense _build(
    String id,
    ExpenseDraft d,
    AppUser by,
    List<String> bills, {
    DateTime? createdAt,
    DateTime? updatedAt,
    RecordStatus status = RecordStatus.active,
    int editCount = 0,
    String code = '',
    String cancelReason = '',
    String cancelledByName = '',
    DateTime? cancelledAt,
  }) {
    final created = createdAt ?? DateTime.now();
    return Expense(
      id: id,
      code: code.isEmpty ? expenseCode(created, id) : code,
      amount: d.amount,
      date: d.date,
      categoryId: d.categoryId,
      categoryName: d.categoryName,
      description: d.description,
      vendor: d.vendor,
      paymentMode: d.paymentMode,
      notes: d.notes,
      billUrls: bills,
      paidBy: by.id,
      paidByName: by.name,
      createdAt: created,
      updatedAt: updatedAt ?? created,
      status: status,
      editCount: editCount,
      cancelReason: cancelReason,
      cancelledByName: cancelledByName,
      cancelledAt: cancelledAt,
      splitWith: [...d.splitWith],
      splitNames: [...d.splitNames],
    );
  }

  @override
  Future<void> addExpense(ExpenseDraft draft, List<PickedImage> bills) async {
    await _delay();
    final me = _me;
    final id = _id('e');
    final e = _build(id, draft, me, _store(bills));
    final list = [e, ..._expenses.value];
    _sortExpenses(list);
    _expenses.value = list;
    _hist(id).value = [HistoryEntry(id: _id('h'), action: 'created', byName: me.name, at: DateTime.now(), changes: const {})];
    _log('create', 'expense', 'Added ₹${draft.amount.toStringAsFixed(0)} · ${draft.categoryName}');
  }

  @override
  Future<void> updateExpense(
    Expense original,
    ExpenseDraft draft, {
    required List<String> keptBillUrls,
    required List<PickedImage> newBills,
  }) async {
    await _delay();
    final me = _me;
    if (original.paidBy != me.id) throw AppException('You can only edit your own expenses.');
    final bills = [...keptBillUrls, ..._store(newBills)];
    final changes = diffExpense(original, draft, original.billUrls.length, bills.length);
    if (changes.isEmpty) return;
    final updated = _build(original.id, draft, me, bills,
        createdAt: original.createdAt, updatedAt: DateTime.now(), editCount: original.editCount + 1, code: original.code);
    final list = [for (final e in _expenses.value) e.id == original.id ? updated : e];
    _sortExpenses(list);
    _expenses.value = list;
    _hist(original.id).value = [
      HistoryEntry(id: _id('h'), action: 'edited', byName: me.name, at: DateTime.now(), changes: changes),
      ..._hist(original.id).value,
    ];
    _log('update', 'expense', 'Edited ${original.code}: ${changes.keys.join(', ')}');
  }

  @override
  Future<void> cancelExpense(Expense expense, String reason) async {
    await _delay();
    final me = _me;
    if (expense.paidBy != me.id && !me.isAdmin) throw AppException('Only the owner or the admin can cancel this expense.');
    final owner = _users.value.firstWhere((u) => u.id == expense.paidBy);
    final cancelled = _build(expense.id, expense.toDraft(), owner, expense.billUrls,
        createdAt: expense.createdAt,
        updatedAt: DateTime.now(),
        status: RecordStatus.cancelled,
        editCount: expense.editCount,
        code: expense.code,
        cancelReason: reason.trim(),
        cancelledByName: me.name,
        cancelledAt: DateTime.now());
    _expenses.value = [for (final e in _expenses.value) e.id == expense.id ? cancelled : e];
    _hist(expense.id).value = [
      HistoryEntry(id: _id('h'), action: 'cancelled', byName: me.name, at: DateTime.now(), changes: const {}, note: reason.trim()),
      ..._hist(expense.id).value,
    ];
    _log('cancel', 'expense', 'Cancelled ${expense.code} (₹${expense.amount.toStringAsFixed(0)}): ${reason.trim()}');
  }

  @override
  Stream<List<HistoryEntry>> watchExpenseHistory(String expenseId) => _hist(expenseId).stream;

  // ── contributions ────────────────────────────────────

  @override
  Stream<List<Contribution>> watchContributions() => _contributions.stream;

  Contribution _contribution(String id, ContributionDraft d, String attachment, String byName,
          {RecordStatus status = RecordStatus.active, String reason = ''}) =>
      Contribution(
        id: id,
        partnerId: d.partnerId,
        partnerName: d.partnerName,
        amount: d.amount,
        date: d.date,
        mode: d.mode,
        reference: d.reference,
        notes: d.notes,
        attachmentUrl: attachment,
        createdByName: byName,
        createdAt: DateTime.now(),
        status: status,
        cancelReason: reason,
      );

  @override
  Future<void> addContribution(ContributionDraft d, PickedImage? attachment) async {
    await _delay();
    if (!_me.isAdmin) throw AppException('Only the admin can record capital contributions.');
    final url = attachment == null ? '' : _store([attachment]).first;
    final list = [_contribution(_id('k'), d, url, _me.name), ..._contributions.value]
      ..sort((a, b) => b.date.compareTo(a.date));
    _contributions.value = list;
    _log('create', 'contribution', 'Recorded ₹${d.amount.toStringAsFixed(0)} capital from ${d.partnerName}');
  }

  @override
  Future<void> cancelContribution(Contribution c, String reason) async {
    await _delay();
    final d = ContributionDraft(
        partnerId: c.partnerId, partnerName: c.partnerName, amount: c.amount, date: c.date, mode: c.mode, reference: c.reference, notes: c.notes);
    _contributions.value = [
      for (final x in _contributions.value)
        x.id == c.id ? _contribution(c.id, d, c.attachmentUrl, c.createdByName, status: RecordStatus.cancelled, reason: reason.trim()) : x
    ];
    _log('cancel', 'contribution', 'Cancelled ₹${c.amount.toStringAsFixed(0)} from ${c.partnerName}: ${reason.trim()}');
  }

  // ── meetings ─────────────────────────────────────────

  @override
  Stream<List<Meeting>> watchMeetings() => _meetings.stream;

  @override
  Future<String> saveMeeting(Meeting m) async {
    await _delay();
    final me = _me;
    final isNew = m.id.isEmpty;
    final saved = m.copy()
      ..id = isNew ? _id('m') : m.id
      ..createdByName = isNew ? me.name : m.createdByName
      ..createdAt = isNew ? DateTime.now() : m.createdAt
      ..updatedByName = me.name
      ..updatedAt = DateTime.now();
    final list = isNew ? [saved, ..._meetings.value] : [for (final x in _meetings.value) x.id == saved.id ? saved : x];
    list.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    _meetings.value = list;
    _log(isNew ? 'create' : 'update', 'meeting', '${isNew ? 'Scheduled' : 'Updated'} meeting "${m.title}"');
    return saved.id;
  }

  @override
  Stream<List<ActionItem>> watchActions(String meetingId) => _acts(meetingId).stream;

  @override
  Future<void> saveAction(String meetingId, ActionItem item) async {
    await _delay();
    final live = _acts(meetingId);
    if (item.id.isEmpty) {
      item
        ..id = _id('t')
        ..createdAt = DateTime.now();
      live.value = [...live.value, item];
    } else {
      live.value = [for (final a in live.value) a.id == item.id ? item : a];
    }
    _log('update', 'action', 'Action for ${item.assigneeName}: ${item.text}');
  }

  @override
  Future<void> deleteAction(String meetingId, ActionItem item) async {
    final live = _acts(meetingId);
    live.value = live.value.where((a) => a.id != item.id).toList();
    _log('delete', 'action', 'Removed action "${item.text}"');
  }

  @override
  Future<void> setActionStatus(String meetingId, ActionItem item, ActionStatus status) async {
    final live = _acts(meetingId);
    live.value = [
      for (final a in live.value)
        if (a.id == item.id)
          (ActionItem.fromMap(a.id, {...a.toMap(), 'status': status.key, 'createdAt': a.createdAt}))
        else
          a
    ];
    _log('update', 'action', '"${item.text}" → ${status.label}');
  }

  // ── audit ────────────────────────────────────────────

  @override
  Stream<List<AuditEntry>> watchAudit() => _audit.stream;

  // ── seed data ────────────────────────────────────────

  void _seed() {
    final now = DateTime.now();
    DateTime ago(int days, [int hour = 11]) => DateTime(now.year, now.month, now.day, hour).subtract(Duration(days: days));

    final users = [
      AppUser(id: 'u1', name: 'Anil Kumar', email: 'anil@demo.app', phone: '98470 11111', role: UserRole.admin, canManageMeetings: true),
      const AppUser(id: 'u2', name: 'Riyas Muhammed', email: 'riyas@demo.app', phone: '98470 22222', canManageMeetings: true),
      const AppUser(id: 'u3', name: 'Jomon Joseph', email: 'jomon@demo.app', phone: '98470 33333'),
      const AppUser(id: 'u4', name: 'Shibu Thomas', email: 'shibu@demo.app', phone: '98470 44444'),
      const AppUser(id: 'u5', name: 'Faisal Rahman', email: 'faisal@demo.app', phone: '98470 55555'),
      const AppUser(id: 'u6', name: 'Pradeep Nair', email: 'pradeep@demo.app', phone: '98470 66666'),
    ];
    _users.value = users;

    _categories.value = [
      for (var i = 0; i < defaultCategories.length; i++)
        ExpenseCategory(
          id: 'c$i',
          name: defaultCategories[i].name,
          icon: defaultCategories[i].icon,
          color: defaultCategories[i].color,
          hint: defaultCategories[i].hint,
          order: i,
        ),
    ];
    ExpenseCategory cat(int i) => _categories.value[i];
    AppUser u(int i) => users[i - 1];

    final rows = <(int, double, int, int, String, String, String)>[
      // (user, amount, category, daysAgo, description, vendor, mode)
      (1, 150000, 0, 40, 'Shop advance – MG Road unit', 'Varghese Buildings', 'bank'),
      (1, 25000, 0, 40, 'First month rent', 'Varghese Buildings', 'bank'),
      (2, 68000, 1, 32, 'False ceiling & gypsum work', 'Cochin Interiors', 'upi'),
      (3, 42500, 2, 28, 'Display racks (6 units)', 'Royal Furniture', 'upi'),
      (4, 18500, 3, 25, 'LED panel lights & spot lights', 'Bright Electricals', 'cash'),
      (2, 22000, 1, 22, 'Wall painting – Asian Royale', 'Colour Home', 'cash'),
      (5, 3200, 4, 20, 'Trip to Tiruppur for supplier visit', 'KSRTC / Taxi', 'cash'),
      (6, 15000, 6, 18, 'Interior designer fee (2nd part)', 'Studio Nila', 'bank'),
      (3, 9600, 2, 15, 'Mannequins (4 nos)', 'Display World', 'upi'),
      (4, 27500, 3, 12, 'CCTV – 4 camera kit', 'SecureEye', 'card'),
      (5, 1450, 5, 10, 'Partners meeting – lunch', 'Hotel Abad', 'upi'),
      (6, 7800, 7, 8, 'Trade license & GST registration', 'Akshaya / CA office', 'bank'),
      (1, 24000, 8, 6, 'Shop name board (ACP + LED)', 'Signature Signs', 'upi'),
      (2, 860, 5, 3, 'Tea & snacks for workers', 'Local bakery', 'cash'),
      (4, 32000, 3, 2, 'Billing computer + printer', 'Tech Point', 'card'),
      (3, 5400, 9, 1, 'Packing covers & tags (sample)', 'Print House', 'cash'),
    ];
    final expenses = <Expense>[];
    for (final r in rows) {
      final id = _id('e');
      final c = cat(r.$3);
      final created = ago(r.$4, 18);
      expenses.add(_build(
        id,
        ExpenseDraft(amount: r.$2, date: ago(r.$4), categoryId: c.id, categoryName: c.name, description: r.$5, vendor: r.$6, paymentMode: r.$7),
        u(r.$1),
        const [],
        createdAt: created,
      ));
      _hist(id).value = [HistoryEntry(id: _id('h'), action: 'created', byName: u(r.$1).name, at: created, changes: const {})];
    }
    // One cancelled record (duplicate entry) to show the soft-delete trail.
    final dupId = _id('e');
    final dupCreated = ago(9, 19);
    expenses.add(_build(
      dupId,
      ExpenseDraft(amount: 1450, date: ago(10), categoryId: cat(5).id, categoryName: cat(5).name, description: 'Partners meeting – lunch', vendor: 'Hotel Abad', paymentMode: 'upi'),
      u(5),
      const [],
      createdAt: dupCreated,
      status: RecordStatus.cancelled,
      cancelReason: 'Duplicate entry',
      cancelledByName: u(1).name,
      cancelledAt: ago(9, 20),
    ));
    _hist(dupId).value = [
      HistoryEntry(id: _id('h'), action: 'cancelled', byName: u(1).name, at: ago(9, 20), changes: const {}, note: 'Duplicate entry'),
      HistoryEntry(id: _id('h'), action: 'created', byName: u(5).name, at: dupCreated, changes: const {}),
    ];
    _sortExpenses(expenses);
    _expenses.value = expenses;

    final contributions = <Contribution>[];
    for (final (i, amt, days) in [(1, 300000.0, 45), (2, 200000.0, 44), (3, 200000.0, 44), (4, 150000.0, 43), (5, 150000.0, 41), (6, 100000.0, 38)]) {
      contributions.add(_contribution(
        _id('k'),
        ContributionDraft(partnerId: u(i).id, partnerName: u(i).name, amount: amt, date: ago(days), mode: 'bank', reference: 'NEFT${100230 + i * 7}'),
        '',
        u(1).name,
      ));
    }
    contributions.sort((a, b) => b.date.compareTo(a.date));
    _contributions.value = contributions;

    final m1 = Meeting(
      id: 'm1',
      title: 'Weekly partners meeting #4',
      dateTime: ago(5, 19),
      venue: 'Shop premises, MG Road',
      attendeeIds: ['u1', 'u2', 'u3', 'u4', 'u6'],
      agenda: ['Interior work progress', 'Opening date', 'Initial stock budget'],
      discussion: 'Interior work is ~80% complete. Electrical finishing pending. Discussed supplier shortlist from Tiruppur and Surat.',
      decisions: ['Target opening on the 1st of next month', 'Initial stock budget capped at ₹6 lakh'],
      createdByName: u(1).name,
      updatedByName: u(2).name,
      createdAt: ago(6),
      updatedAt: ago(5, 21),
    );
    final m2 = Meeting(
      id: 'm2',
      title: 'Weekly partners meeting #5',
      dateTime: DateTime(now.year, now.month, now.day, 19).add(const Duration(days: 2)),
      online: true,
      venue: 'Google Meet',
      attendeeIds: users.map((e) => e.id).toList(),
      agenda: ['Finalise opening ceremony', 'Staff hiring', 'Billing software'],
      createdByName: u(2).name,
      createdAt: ago(1),
    );
    _meetings.value = [m2, m1];
    _acts('m1').value = [
      ActionItem(id: 't1', text: 'Get 3 quotes for billing software', assigneeId: 'u4', assigneeName: u(4).name, dueDate: ago(-3), status: ActionStatus.inProgress, createdAt: ago(5)),
      ActionItem(id: 't2', text: 'Confirm name board installation date', assigneeId: 'u1', assigneeName: u(1).name, dueDate: ago(1), status: ActionStatus.done, createdAt: ago(5)),
      ActionItem(id: 't3', text: 'Shortlist 2 sales staff', assigneeId: 'u3', assigneeName: u(3).name, dueDate: ago(-5), createdAt: ago(5)),
    ];

    _audit.value = [
      AuditEntry(id: 'a1', action: 'cancel', entity: 'expense', summary: 'Cancelled duplicate lunch entry (₹1450): Duplicate entry', actorName: u(1).name, at: ago(9, 20)),
      AuditEntry(id: 'a2', action: 'create', entity: 'meeting', summary: 'Scheduled meeting "Weekly partners meeting #4"', actorName: u(1).name, at: ago(6)),
      AuditEntry(id: 'a3', action: 'setup', entity: 'shop', summary: 'Set up "Aanya Ladies Wear" and default categories', actorName: u(1).name, at: ago(46)),
    ];
  }
}
