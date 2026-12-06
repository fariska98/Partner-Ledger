import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/formatters.dart';
import '../data/repository.dart';
import '../models/models.dart';

enum SessionStatus { loading, signedOut, signedIn, inactive }

/// Holds the session and live copies of the shared data (small: a few
/// hundred records), and derives the figures the dashboard and reports show.
class AppState extends ChangeNotifier {
  AppState(this.repo) {
    _sessionSub = repo.watchSession().listen(_onSession, onError: (_) => _onSession(null));
  }

  final AppRepository repo;
  late final StreamSubscription<AppUser?> _sessionSub;
  final List<StreamSubscription<dynamic>> _subs = [];

  SessionStatus status = SessionStatus.loading;
  AppUser? me;
  AppConfig config = const AppConfig();
  List<AppUser> users = [];
  List<ExpenseCategory> categories = [];
  List<Expense> expenses = [];
  List<Contribution> contributions = [];
  List<Meeting> meetings = [];
  bool expensesLoaded = false;

  void _onSession(AppUser? user) {
    final wasId = me?.id;
    me = user;
    if (user == null) {
      status = SessionStatus.signedOut;
      _stopData();
    } else if (!user.active) {
      status = SessionStatus.inactive;
      _stopData();
    } else {
      status = SessionStatus.signedIn;
      if (wasId != user.id || _subs.isEmpty) _startData();
    }
    notifyListeners();
  }

  void _startData() {
    _stopData();
    void on<T>(Stream<T> s, void Function(T) apply) {
      _subs.add(s.listen((v) {
        apply(v);
        notifyListeners();
      }, onError: (Object e) => debugPrint('stream error: $e')));
    }

    on(repo.watchConfig(), (v) => config = v);
    on(repo.watchUsers(), (v) => users = v);
    on(repo.watchCategories(), (v) => categories = v);
    on(repo.watchExpenses(), (v) {
      expenses = v;
      expensesLoaded = true;
    });
    on(repo.watchContributions(), (v) => contributions = v);
    on(repo.watchMeetings(), (v) => meetings = v);
  }

  void _stopData() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    users = [];
    categories = [];
    expenses = [];
    contributions = [];
    meetings = [];
    expensesLoaded = false;
  }

  @override
  void dispose() {
    _sessionSub.cancel();
    _stopData();
    super.dispose();
  }

  // ── lookups ──────────────────────────────────────────

  bool get isAdmin => me?.isAdmin ?? false;
  bool get canManageMeetings => me?.managesMeetings ?? false;

  List<AppUser> get partners => users;
  List<AppUser> get activePartners => users.where((u) => u.active).toList();
  List<ExpenseCategory> get activeCategories => categories.where((c) => c.active).toList();

  AppUser? userById(String id) => users.where((u) => u.id == id).firstOrNull;
  ExpenseCategory? categoryById(String id) => categories.where((c) => c.id == id).firstOrNull;

  // ── figures ──────────────────────────────────────────

  /// Cancelled records never count towards totals (FRD §11).
  List<Expense> get activeExpenses => expenses.where((e) => e.isActive).toList();
  List<Contribution> get activeContributions => contributions.where((c) => c.isActive).toList();

  double get totalExpense => activeExpenses.fold(0, (s, e) => s + e.amount);
  /// Money handed in directly (bank transfer, cash to the pool, …).
  double get directCapital => activeContributions.fold(0, (s, c) => s + c.amount);

  /// All capital: direct contributions plus every pre-opening expense.
  double get totalCapital => directCapital + activeExpenses.where(countsAsCapital).fold(0.0, (s, e) => s + e.amount);

  /// Before the shop opens, every expense is part of the partners' investment:
  /// a bill paid alone is the payer's capital, and a split bill (paid from
  /// pooled money) is each partner's equal share. Pooled money itself is
  /// therefore NOT recorded as a contribution, or it would count twice.
  bool countsAsCapital(Expense e) {
    if (!e.isActive) return false;
    final opening = config.openingDate;
    return opening == null || dayOnly(e.date).isBefore(dayOnly(opening));
  }

  double capitalFromExpenses(String userId) =>
      activeExpenses.where(countsAsCapital).fold(0, (s, e) => s + e.shareOf(userId));

  /// A partner's total capital: direct contributions + their share of pre-opening expenses.
  double capitalOf(String userId) => contributedBy(userId) + capitalFromExpenses(userId);

  /// The partner's share of all expenses: whole amounts they paid alone, plus
  /// their equal share of split expenses.
  double spentBy(String userId) => activeExpenses.fold(0, (s, e) => s + e.shareOf(userId));
  double contributedBy(String userId) =>
      activeContributions.where((c) => c.partnerId == userId).fold(0, (s, c) => s + c.amount);

  Map<String, double> get spendByPartner {
    final m = <String, double>{};
    for (final e in activeExpenses) {
      for (final id in e.isSplit ? e.splitWith : [e.paidBy]) {
        m[id] = (m[id] ?? 0) + e.shareOf(id);
      }
    }
    return m;
  }

  /// categoryId -> total, sorted high to low.
  List<MapEntry<String, double>> categoryTotals([Iterable<Expense>? source]) {
    final m = <String, double>{};
    for (final e in source ?? activeExpenses) {
      if (!e.isActive) continue;
      m[e.categoryId] = (m[e.categoryId] ?? 0) + e.amount;
    }
    return m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  Meeting? get nextMeeting {
    final upcoming = meetings.where((m) => m.dateTime.isAfter(DateTime.now())).toList()
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
    return upcoming.firstOrNull;
  }
}
