import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../core/catalog.dart';
import '../core/streams.dart';
import '../models/models.dart';
import 'repository.dart';

class FirebaseRepository implements AppRepository {
  FirebaseRepository() {
    _db.settings = const Settings(
      persistenceEnabled: true, // offline: entries are cached and synced later
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
  }

  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;
  final _storage = FirebaseStorage.instance;

  AppUser? _me;

  @override
  bool get isDemo => false;

  CollectionReference<Map<String, dynamic>> get _users => _db.collection('users');
  CollectionReference<Map<String, dynamic>> get _expenses => _db.collection('expenses');
  CollectionReference<Map<String, dynamic>> get _categories => _db.collection('categories');
  CollectionReference<Map<String, dynamic>> get _contributions => _db.collection('contributions');
  CollectionReference<Map<String, dynamic>> get _meetings => _db.collection('meetings');
  CollectionReference<Map<String, dynamic>> get _audit => _db.collection('auditLogs');
  DocumentReference<Map<String, dynamic>> get _config => _db.collection('config').doc('app');

  AppUser get _requireMe {
    final me = _me;
    if (me == null || !me.active) throw AppException('Please sign in again.');
    return me;
  }

  // ── helpers ──────────────────────────────────────────

  static Object? _conv(Object? v) {
    if (v is Timestamp) return v.toDate();
    if (v is Map) return v.map((k, e) => MapEntry('$k', _conv(e)));
    if (v is List) return v.map(_conv).toList();
    return v;
  }

  static Map<String, dynamic> _data(DocumentSnapshot<Map<String, dynamic>> d) =>
      (_conv(d.data() ?? <String, dynamic>{}) as Map<String, dynamic>);

  /// Commits a batch. With offline persistence the local cache updates instantly,
  /// but the future only completes after the server acknowledges — so a slow or
  /// missing network must not block the UI.
  Future<void> _commit(WriteBatch batch) async {
    try {
      await batch.commit().timeout(const Duration(seconds: 10));
    } on TimeoutException {
      // Saved locally; Firestore syncs it when the connection returns.
    } on FirebaseException catch (e) {
      throw AppException(_firebaseMessage(e));
    }
  }

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on FirebaseAuthException catch (e) {
      throw AppException(_authMessage(e));
    } on FirebaseException catch (e) {
      throw AppException(_firebaseMessage(e));
    }
  }

  static String _authMessage(FirebaseAuthException e) => switch (e.code) {
        'invalid-email' => 'That email address looks wrong.',
        'user-disabled' => 'This account has been disabled.',
        'user-not-found' || 'wrong-password' || 'invalid-credential' => 'Email or password is incorrect.',
        'email-already-in-use' => 'An account with this email already exists.',
        'weak-password' => 'Password must be at least 6 characters.',
        'too-many-requests' => 'Too many attempts. Please wait a minute and try again.',
        'network-request-failed' => 'No internet connection.',
        _ => e.message ?? 'Sign-in failed (${e.code}).',
      };

  static String _firebaseMessage(FirebaseException e) => switch (e.code) {
        'permission-denied' || 'unauthorized' => 'You don\'t have permission to do that.',
        'unavailable' => 'Server unreachable. Check your internet connection.',
        _ => e.message ?? 'Something went wrong (${e.code}).',
      };

  void _addAudit(WriteBatch b, String action, String entity, String entityId, String summary) {
    final me = _requireMe;
    b.set(_audit.doc(), {
      'action': action,
      'entity': entity,
      'entityId': entityId,
      'summary': summary,
      'actorId': me.id,
      'actorName': me.name,
      'at': FieldValue.serverTimestamp(),
    });
  }

  Future<List<String>> _upload(List<PickedImage> images, String folder) async {
    final urls = <String>[];
    for (var i = 0; i < images.length; i++) {
      final img = images[i];
      final ext = img.name.contains('.') ? img.name.split('.').last.toLowerCase() : 'jpg';
      final ref = _storage.ref('$folder/${DateTime.now().millisecondsSinceEpoch}_$i.$ext');
      try {
        await ref.putData(img.bytes, SettableMetadata(contentType: ext == 'png' ? 'image/png' : 'image/jpeg'));
        urls.add(await ref.getDownloadURL());
      } on FirebaseException catch (e) {
        throw AppException(switch (e.code) {
          'unauthorized' => 'Bill upload was refused. Images must be under 5 MB.',
          'retry-limit-exceeded' || 'canceled' => 'Bill upload failed — photos need an internet connection.',
          'bucket-not-found' || 'project-not-found' || 'object-not-found' || 'unknown' =>
            'Photo storage isn\'t switched on for this shop yet. Remove the photo to save, and ask the admin.',
          _ => 'Bill upload failed (${e.code}). Remove the photo to save without it.',
        });
      }
    }
    return urls;
  }

  // ── session & auth ───────────────────────────────────

  @override
  Stream<AppUser?> watchSession() {
    // switchLatest, not asyncExpand: the profile listener never completes, so
    // asyncExpand would queue the sign-out event behind it forever.
    return switchLatest<User?, AppUser?>(_auth.authStateChanges(), (user) {
      if (user == null) {
        _me = null;
        return Stream<AppUser?>.value(null);
      }
      final noAccess = AppUser(id: user.uid, name: '', email: user.email ?? '', active: false);
      return _users.doc(user.uid).snapshots().transform(
            StreamTransformer<DocumentSnapshot<Map<String, dynamic>>, AppUser?>.fromHandlers(
              handleData: (snap, sink) {
                final me = snap.exists ? AppUser.fromMap(snap.id, _data(snap)) : noAccess;
                _me = me;
                sink.add(me);
              },
              // Profile unreadable: show the "no access" screen (which has Sign out)
              // instead of leaving the app on a spinner.
              handleError: (_, _, sink) {
                _me = null;
                sink.add(noAccess);
              },
            ),
          );
    });
  }

  @override
  Future<bool> isSetupDone() async {
    try {
      final snap = await _config.get();
      return snap.exists;
    } catch (_) {
      return true; // offline/unknown: don't offer setup
    }
  }

  @override
  Future<void> setupAdmin({
    required String shopName,
    required String name,
    required String email,
    required String phone,
    required String password,
  }) =>
      _guard(() async {
        final cred = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
        final uid = cred.user!.uid;
        final b = _db.batch();
        b.set(_users.doc(uid), {
          'name': name.trim(),
          'email': email.trim(),
          'phone': phone.trim(),
          'role': 'admin',
          'active': true,
          'canManageMeetings': true,
          'createdAt': FieldValue.serverTimestamp(),
        });
        b.set(_config, {
          'adminUid': uid,
          'shopName': shopName.trim(),
          'createdAt': FieldValue.serverTimestamp(),
        });
        await b.commit();
        _me = AppUser(id: uid, name: name.trim(), email: email.trim(), role: UserRole.admin);

        // Second batch: rules only see the admin's profile once it exists.
        final seed = _db.batch();
        for (var i = 0; i < defaultCategories.length; i++) {
          final c = defaultCategories[i];
          seed.set(_categories.doc(), {
            'name': c.name,
            'icon': c.icon,
            'color': c.color,
            'hint': c.hint,
            'active': true,
            'order': i,
          });
        }
        _addAudit(seed, 'setup', 'shop', 'app', 'Set up "${shopName.trim()}" and default categories');
        await _commit(seed);
      });

  @override
  Future<void> signIn(String email, String password) =>
      _guard(() => _auth.signInWithEmailAndPassword(email: email.trim(), password: password));

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> sendPasswordReset(String email) => _guard(() => _auth.sendPasswordResetEmail(email: email.trim()));

  // ── shop & partners ──────────────────────────────────

  @override
  Stream<AppConfig> watchConfig() =>
      _config.snapshots().map((s) => s.exists ? AppConfig.fromMap(_data(s)) : const AppConfig());

  @override
  Future<void> updateShopName(String name) => _guard(() async {
        final b = _db.batch();
        b.update(_config, {'shopName': name.trim()});
        _addAudit(b, 'update', 'shop', 'app', 'Renamed shop to "${name.trim()}"');
        await _commit(b);
      });

  @override
  Future<void> updateOpeningDate(DateTime? date) => _guard(() async {
        final b = _db.batch();
        b.update(_config, {'openingDate': date ?? FieldValue.delete()});
        _addAudit(b, 'update', 'shop', 'app',
            date == null ? 'Cleared the shop opening date' : 'Set shop opening date to ${date.day}-${date.month}-${date.year}');
        await _commit(b);
      });

  @override
  Stream<List<AppUser>> watchUsers() => _users
      .orderBy('name')
      .snapshots()
      .map((q) => q.docs.map((d) => AppUser.fromMap(d.id, _data(d))).toList());

  @override
  Future<void> createPartner({
    required String name,
    required String email,
    required String phone,
    required String password,
    required bool canManageMeetings,
  }) =>
      _guard(() async {
        _requireMe;
        // A secondary app instance creates the login without signing the admin out.
        FirebaseApp helper;
        try {
          helper = Firebase.app('partner-creator');
        } catch (_) {
          helper = await Firebase.initializeApp(name: 'partner-creator', options: Firebase.app().options);
        }
        final helperAuth = FirebaseAuth.instanceFor(app: helper);
        final cred = await helperAuth.createUserWithEmailAndPassword(email: email.trim(), password: password);
        await helperAuth.signOut();

        final uid = cred.user!.uid;
        final b = _db.batch();
        b.set(_users.doc(uid), {
          'name': name.trim(),
          'email': email.trim(),
          'phone': phone.trim(),
          'role': 'partner',
          'active': true,
          'canManageMeetings': canManageMeetings,
          'createdAt': FieldValue.serverTimestamp(),
        });
        _addAudit(b, 'create', 'partner', uid, 'Added partner ${name.trim()}');
        await _commit(b);
      });

  @override
  Future<void> updateUser(AppUser user) => _guard(() async {
        final b = _db.batch();
        b.update(_users.doc(user.id), {
          'name': user.name,
          'phone': user.phone,
          'active': user.active,
          'canManageMeetings': user.canManageMeetings,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        _addAudit(b, 'update', 'partner', user.id,
            'Updated ${user.name}: ${user.active ? 'active' : 'disabled'}, meetings ${user.canManageMeetings ? 'allowed' : 'view only'}');
        await _commit(b);
      });

  @override
  Future<void> updateMyProfile({required String name, required String phone}) => _guard(() async {
        final me = _requireMe;
        final b = _db.batch();
        b.update(_users.doc(me.id), {'name': name.trim(), 'phone': phone.trim(), 'updatedAt': FieldValue.serverTimestamp()});
        await _commit(b);
      });

  // ── categories ───────────────────────────────────────

  @override
  Stream<List<ExpenseCategory>> watchCategories() => _categories
      .orderBy('order')
      .snapshots()
      .map((q) => q.docs.map((d) => ExpenseCategory.fromMap(d.id, _data(d))).toList());

  @override
  Future<void> saveCategory(ExpenseCategory c) => _guard(() async {
        final b = _db.batch();
        final isNew = c.id.isEmpty;
        final ref = isNew ? _categories.doc() : _categories.doc(c.id);
        final data = c.toMap();
        if (isNew) data['order'] = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        b.set(ref, data, SetOptions(merge: true));
        _addAudit(b, isNew ? 'create' : 'update', 'category', ref.id,
            '${isNew ? 'Added' : 'Updated'} category "${c.name}"${c.active ? '' : ' (disabled)'}');
        await _commit(b);
      });

  // ── expenses ─────────────────────────────────────────

  @override
  Stream<List<Expense>> watchExpenses() => _expenses
      .orderBy('date', descending: true)
      .snapshots()
      .map((q) => q.docs.map((d) => Expense.fromMap(d.id, _data(d))).toList());

  @override
  Future<void> addExpense(ExpenseDraft draft, List<PickedImage> bills) => _guard(() async {
        final me = _requireMe;
        final ref = _expenses.doc();
        final urls = await _upload(bills, 'bills/${me.id}/${ref.id}');
        final b = _db.batch();
        b.set(ref, {
          ...draft.toMap(),
          'code': expenseCode(DateTime.now(), ref.id),
          'billUrls': urls,
          // Ownership always comes from the authenticated user (rules check this too).
          'paidBy': me.id,
          'paidByName': me.name,
          'createdBy': me.id,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'status': 'active',
          'editCount': 0,
        });
        b.set(ref.collection('history').doc(), {
          'action': 'created',
          'by': me.id,
          'byName': me.name,
          'at': FieldValue.serverTimestamp(),
          'changes': <String, dynamic>{},
          'note': '',
        });
        _addAudit(b, 'create', 'expense', ref.id, 'Added ₹${draft.amount.toStringAsFixed(0)} · ${draft.categoryName}');
        await _commit(b);
      });

  @override
  Future<void> updateExpense(
    Expense original,
    ExpenseDraft draft, {
    required List<String> keptBillUrls,
    required List<PickedImage> newBills,
  }) =>
      _guard(() async {
        final me = _requireMe;
        if (original.paidBy != me.id) throw AppException('You can only edit your own expenses.');
        if (!original.isActive) throw AppException('Cancelled expenses cannot be edited.');
        final added = await _upload(newBills, 'bills/${me.id}/${original.id}');
        final bills = [...keptBillUrls, ...added];
        final changes = diffExpense(original, draft, original.billUrls.length, bills.length);
        if (changes.isEmpty) return;
        final ref = _expenses.doc(original.id);
        final b = _db.batch();
        b.update(ref, {
          ...draft.toMap(),
          'billUrls': bills,
          'updatedAt': FieldValue.serverTimestamp(),
          'editCount': FieldValue.increment(1),
        });
        b.set(ref.collection('history').doc(), {
          'action': 'edited',
          'by': me.id,
          'byName': me.name,
          'at': FieldValue.serverTimestamp(),
          'changes': changes,
          'note': '',
        });
        _addAudit(b, 'update', 'expense', ref.id, 'Edited ${original.code}: ${changes.keys.join(', ')}');
        await _commit(b);
      });

  @override
  Future<void> cancelExpense(Expense expense, String reason) => _guard(() async {
        final me = _requireMe;
        if (expense.paidBy != me.id && !me.isAdmin) {
          throw AppException('Only the owner or the admin can cancel this expense.');
        }
        final ref = _expenses.doc(expense.id);
        final b = _db.batch();
        b.update(ref, {
          'status': 'cancelled',
          'cancelReason': reason.trim(),
          'cancelledBy': me.id,
          'cancelledByName': me.name,
          'cancelledAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        b.set(ref.collection('history').doc(), {
          'action': 'cancelled',
          'by': me.id,
          'byName': me.name,
          'at': FieldValue.serverTimestamp(),
          'changes': <String, dynamic>{},
          'note': reason.trim(),
        });
        _addAudit(b, 'cancel', 'expense', ref.id, 'Cancelled ${expense.code} (₹${expense.amount.toStringAsFixed(0)}): ${reason.trim()}');
        await _commit(b);
      });

  @override
  Stream<List<HistoryEntry>> watchExpenseHistory(String expenseId) => _expenses
      .doc(expenseId)
      .collection('history')
      .orderBy('at', descending: true)
      .snapshots()
      .map((q) => q.docs.map((d) => HistoryEntry.fromMap(d.id, _data(d))).toList());

  // ── contributions ────────────────────────────────────

  @override
  Stream<List<Contribution>> watchContributions() => _contributions
      .orderBy('date', descending: true)
      .snapshots()
      .map((q) => q.docs.map((d) => Contribution.fromMap(d.id, _data(d))).toList());

  @override
  Future<void> addContribution(ContributionDraft d, PickedImage? attachment) => _guard(() async {
        final me = _requireMe;
        if (!me.isAdmin) throw AppException('Only the admin can record capital contributions.');
        final ref = _contributions.doc();
        final urls = attachment == null ? <String>[] : await _upload([attachment], 'contributions/${ref.id}');
        final b = _db.batch();
        b.set(ref, {
          'partnerId': d.partnerId,
          'partnerName': d.partnerName,
          'amount': d.amount,
          'date': d.date,
          'mode': d.mode,
          'reference': d.reference.trim(),
          'notes': d.notes.trim(),
          'attachmentUrl': urls.isEmpty ? '' : urls.first,
          'createdBy': me.id,
          'createdByName': me.name,
          'createdAt': FieldValue.serverTimestamp(),
          'status': 'active',
        });
        _addAudit(b, 'create', 'contribution', ref.id, 'Recorded ₹${d.amount.toStringAsFixed(0)} capital from ${d.partnerName}');
        await _commit(b);
      });

  @override
  Future<void> cancelContribution(Contribution c, String reason) => _guard(() async {
        final b = _db.batch();
        b.update(_contributions.doc(c.id), {
          'status': 'cancelled',
          'cancelReason': reason.trim(),
          'cancelledAt': FieldValue.serverTimestamp(),
        });
        _addAudit(b, 'cancel', 'contribution', c.id, 'Cancelled ₹${c.amount.toStringAsFixed(0)} from ${c.partnerName}: ${reason.trim()}');
        await _commit(b);
      });

  // ── meetings ─────────────────────────────────────────

  @override
  Stream<List<Meeting>> watchMeetings() => _meetings
      .orderBy('dateTime', descending: true)
      .snapshots()
      .map((q) => q.docs.map((d) => Meeting.fromMap(d.id, _data(d))).toList());

  @override
  Future<String> saveMeeting(Meeting m) => _guard(() async {
        final me = _requireMe;
        final isNew = m.id.isEmpty;
        final ref = isNew ? _meetings.doc() : _meetings.doc(m.id);
        final b = _db.batch();
        b.set(
          ref,
          {
            ...m.toMap(),
            if (isNew) 'createdBy': me.id,
            if (isNew) 'createdByName': me.name,
            if (isNew) 'createdAt': FieldValue.serverTimestamp(),
            'updatedBy': me.id,
            'updatedByName': me.name,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
        _addAudit(b, isNew ? 'create' : 'update', 'meeting', ref.id, '${isNew ? 'Scheduled' : 'Updated'} meeting "${m.title}"');
        await _commit(b);
        return ref.id;
      });

  @override
  Stream<List<ActionItem>> watchActions(String meetingId) => _meetings
      .doc(meetingId)
      .collection('actions')
      .orderBy('createdAt')
      .snapshots()
      .map((q) => q.docs.map((d) => ActionItem.fromMap(d.id, _data(d))).toList());

  @override
  Future<void> saveAction(String meetingId, ActionItem item) => _guard(() async {
        final me = _requireMe;
        final col = _meetings.doc(meetingId).collection('actions');
        final isNew = item.id.isEmpty;
        final ref = isNew ? col.doc() : col.doc(item.id);
        final b = _db.batch();
        b.set(
          ref,
          {
            ...item.toMap(),
            if (isNew) 'createdAt': FieldValue.serverTimestamp(),
            'updatedBy': me.id,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
        _addAudit(b, isNew ? 'create' : 'update', 'action', ref.id, 'Action for ${item.assigneeName}: ${item.text}');
        await _commit(b);
      });

  @override
  Future<void> deleteAction(String meetingId, ActionItem item) => _guard(() async {
        final b = _db.batch();
        b.delete(_meetings.doc(meetingId).collection('actions').doc(item.id));
        _addAudit(b, 'delete', 'action', item.id, 'Removed action "${item.text}"');
        await _commit(b);
      });

  @override
  Future<void> setActionStatus(String meetingId, ActionItem item, ActionStatus status) => _guard(() async {
        final me = _requireMe;
        final b = _db.batch();
        b.update(_meetings.doc(meetingId).collection('actions').doc(item.id), {
          'status': status.key,
          'updatedBy': me.id,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        _addAudit(b, 'update', 'action', item.id, '"${item.text}" → ${status.label}');
        await _commit(b);
      });

  // ── audit ────────────────────────────────────────────

  @override
  Stream<List<AuditEntry>> watchAudit() => _audit
      .orderBy('at', descending: true)
      .limit(300)
      .snapshots()
      .map((q) => q.docs.map((d) => AuditEntry.fromMap(d.id, _data(d))).toList());
}
