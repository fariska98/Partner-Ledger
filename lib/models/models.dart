import 'dart:typed_data';

DateTime? _dt(Object? v) => v is DateTime ? v : null;
double _num(Object? v) => v is num ? v.toDouble() : 0;
String _str(Object? v) => v is String ? v : '';
List<String> _strList(Object? v) => v is List ? v.whereType<String>().toList() : <String>[];

enum UserRole { admin, partner }

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.phone = '',
    this.role = UserRole.partner,
    this.active = true,
    this.canManageMeetings = false,
    this.createdAt,
  });

  final String id;
  final String name;
  final String email;
  final String phone;
  final UserRole role;
  final bool active;
  final bool canManageMeetings;
  final DateTime? createdAt;

  bool get isAdmin => role == UserRole.admin;
  bool get managesMeetings => isAdmin || canManageMeetings;

  factory AppUser.fromMap(String id, Map<String, dynamic> m) => AppUser(
        id: id,
        name: _str(m['name']),
        email: _str(m['email']),
        phone: _str(m['phone']),
        role: m['role'] == 'admin' ? UserRole.admin : UserRole.partner,
        active: m['active'] != false,
        canManageMeetings: m['canManageMeetings'] == true,
        createdAt: _dt(m['createdAt']),
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'email': email,
        'phone': phone,
        'role': role.name,
        'active': active,
        'canManageMeetings': canManageMeetings,
      };

  AppUser copyWith({String? name, String? phone, bool? active, bool? canManageMeetings}) => AppUser(
        id: id,
        name: name ?? this.name,
        email: email,
        phone: phone ?? this.phone,
        role: role,
        active: active ?? this.active,
        canManageMeetings: canManageMeetings ?? this.canManageMeetings,
        createdAt: createdAt,
      );
}

class AppConfig {
  const AppConfig({this.shopName = 'Ladies Wear Boutique', this.adminUid = '', this.openingDate});
  final String shopName;
  final String adminUid;

  /// The day the shop opened. Until it is set, every expense is pre-opening.
  final DateTime? openingDate;

  factory AppConfig.fromMap(Map<String, dynamic> m) => AppConfig(
        shopName: _str(m['shopName']).isEmpty ? 'Ladies Wear Boutique' : _str(m['shopName']),
        adminUid: _str(m['adminUid']),
        openingDate: _dt(m['openingDate']),
      );

  AppConfig copyWith({String? shopName, DateTime? openingDate, bool clearOpeningDate = false}) => AppConfig(
        shopName: shopName ?? this.shopName,
        adminUid: adminUid,
        openingDate: clearOpeningDate ? null : (openingDate ?? this.openingDate),
      );
}

class ExpenseCategory {
  const ExpenseCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    this.hint = '',
    this.active = true,
    this.order = 0,
  });

  final String id;
  final String name;
  final String icon;
  final int color;
  final String hint;
  final bool active;
  final int order;

  factory ExpenseCategory.fromMap(String id, Map<String, dynamic> m) => ExpenseCategory(
        id: id,
        name: _str(m['name']),
        icon: _str(m['icon']),
        color: (m['color'] as num?)?.toInt() ?? 0xFF64748B,
        hint: _str(m['hint']),
        active: m['active'] != false,
        order: (m['order'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'icon': icon,
        'color': color,
        'hint': hint,
        'active': active,
        'order': order,
      };

  ExpenseCategory copyWith({String? name, String? icon, int? color, String? hint, bool? active}) =>
      ExpenseCategory(
        id: id,
        name: name ?? this.name,
        icon: icon ?? this.icon,
        color: color ?? this.color,
        hint: hint ?? this.hint,
        active: active ?? this.active,
        order: order,
      );
}

enum RecordStatus { active, cancelled }

/// The editable part of an expense. Ownership fields (paidBy, createdBy, createdAt)
/// are never part of a draft — the data layer fills them from the signed-in user.
class ExpenseDraft {
  ExpenseDraft({
    required this.amount,
    required this.date,
    required this.categoryId,
    required this.categoryName,
    this.description = '',
    this.vendor = '',
    this.paymentMode = 'cash',
    this.notes = '',
    List<String>? splitWith,
    List<String>? splitNames,
  })  : splitWith = splitWith ?? [],
        splitNames = splitNames ?? [];

  double amount;
  DateTime date;
  String categoryId;
  String categoryName;
  String description;
  String vendor;
  String paymentMode;
  String notes;

  /// Partners who share this expense equally (e.g. paid from money they pooled
  /// with the payer). Empty = not split: the payer bears it all.
  List<String> splitWith;
  List<String> splitNames;

  Map<String, dynamic> toMap() => {
        'amount': amount,
        'date': date,
        'categoryId': categoryId,
        'categoryName': categoryName,
        'description': description,
        'vendor': vendor,
        'paymentMode': paymentMode,
        'notes': notes,
        'splitWith': splitWith,
        'splitNames': splitNames,
      };
}

class Expense {
  const Expense({
    required this.id,
    required this.code,
    required this.amount,
    required this.date,
    required this.categoryId,
    required this.categoryName,
    required this.description,
    required this.vendor,
    required this.paymentMode,
    required this.notes,
    required this.billUrls,
    required this.paidBy,
    required this.paidByName,
    required this.createdAt,
    required this.updatedAt,
    required this.status,
    this.cancelReason = '',
    this.cancelledByName = '',
    this.cancelledAt,
    this.editCount = 0,
    this.splitWith = const [],
    this.splitNames = const [],
  });

  final String id;
  final String code;
  final double amount;
  final DateTime date;
  final String categoryId;
  final String categoryName;
  final String description;
  final String vendor;
  final String paymentMode;
  final String notes;
  final List<String> billUrls;
  final String paidBy;
  final String paidByName;
  final DateTime createdAt;
  final DateTime updatedAt;
  final RecordStatus status;
  final String cancelReason;
  final String cancelledByName;
  final DateTime? cancelledAt;
  final int editCount;
  final List<String> splitWith;
  final List<String> splitNames;

  bool get isActive => status == RecordStatus.active;
  String get title => description.isNotEmpty ? description : categoryName;
  bool get isSplit => splitWith.isNotEmpty;
  double get shareEach => isSplit ? amount / splitWith.length : amount;

  /// How much of this expense [userId] bears.
  double shareOf(String userId) {
    if (!isSplit) return userId == paidBy ? amount : 0;
    return splitWith.contains(userId) ? shareEach : 0;
  }

  /// The payer, or one of the partners it is split with.
  bool involves(String userId) => paidBy == userId || splitWith.contains(userId);

  factory Expense.fromMap(String id, Map<String, dynamic> m) {
    final created = _dt(m['createdAt']) ?? DateTime.now();
    return Expense(
      id: id,
      code: _str(m['code']).isEmpty ? 'EXP-${id.substring(0, id.length.clamp(0, 6)).toUpperCase()}' : _str(m['code']),
      amount: _num(m['amount']),
      date: _dt(m['date']) ?? created,
      categoryId: _str(m['categoryId']),
      categoryName: _str(m['categoryName']),
      description: _str(m['description']),
      vendor: _str(m['vendor']),
      paymentMode: _str(m['paymentMode']).isEmpty ? 'cash' : _str(m['paymentMode']),
      notes: _str(m['notes']),
      billUrls: _strList(m['billUrls']),
      paidBy: _str(m['paidBy']),
      paidByName: _str(m['paidByName']),
      createdAt: created,
      updatedAt: _dt(m['updatedAt']) ?? created,
      status: m['status'] == 'cancelled' ? RecordStatus.cancelled : RecordStatus.active,
      cancelReason: _str(m['cancelReason']),
      cancelledByName: _str(m['cancelledByName']),
      cancelledAt: _dt(m['cancelledAt']),
      editCount: (m['editCount'] as num?)?.toInt() ?? 0,
      splitWith: _strList(m['splitWith']),
      splitNames: _strList(m['splitNames']),
    );
  }

  ExpenseDraft toDraft() => ExpenseDraft(
        amount: amount,
        date: date,
        categoryId: categoryId,
        categoryName: categoryName,
        description: description,
        vendor: vendor,
        paymentMode: paymentMode,
        notes: notes,
        splitWith: [...splitWith],
        splitNames: [...splitNames],
      );
}

/// One entry in an expense's edit/cancel trail.
class HistoryEntry {
  const HistoryEntry({
    required this.id,
    required this.action,
    required this.byName,
    required this.at,
    required this.changes,
    this.note = '',
  });

  final String id;
  final String action; // created | edited | cancelled
  final String byName;
  final DateTime at;
  /// field label -> [before, after]
  final Map<String, List<String>> changes;
  final String note;

  factory HistoryEntry.fromMap(String id, Map<String, dynamic> m) {
    final raw = m['changes'];
    final changes = <String, List<String>>{};
    if (raw is Map) {
      raw.forEach((k, v) {
        if (v is List) changes['$k'] = v.map((e) => '$e').toList();
      });
    }
    return HistoryEntry(
      id: id,
      action: _str(m['action']),
      byName: _str(m['byName']),
      at: _dt(m['at']) ?? DateTime.now(),
      changes: changes,
      note: _str(m['note']),
    );
  }
}

class ContributionDraft {
  ContributionDraft({
    required this.partnerId,
    required this.partnerName,
    required this.amount,
    required this.date,
    this.mode = 'bank',
    this.reference = '',
    this.notes = '',
  });

  String partnerId;
  String partnerName;
  double amount;
  DateTime date;
  String mode;
  String reference;
  String notes;
}

class Contribution {
  const Contribution({
    required this.id,
    required this.partnerId,
    required this.partnerName,
    required this.amount,
    required this.date,
    required this.mode,
    required this.reference,
    required this.notes,
    required this.attachmentUrl,
    required this.createdByName,
    required this.createdAt,
    required this.status,
    this.cancelReason = '',
  });

  final String id;
  final String partnerId;
  final String partnerName;
  final double amount;
  final DateTime date;
  final String mode;
  final String reference;
  final String notes;
  final String attachmentUrl;
  final String createdByName;
  final DateTime createdAt;
  final RecordStatus status;
  final String cancelReason;

  bool get isActive => status == RecordStatus.active;

  factory Contribution.fromMap(String id, Map<String, dynamic> m) => Contribution(
        id: id,
        partnerId: _str(m['partnerId']),
        partnerName: _str(m['partnerName']),
        amount: _num(m['amount']),
        date: _dt(m['date']) ?? DateTime.now(),
        mode: _str(m['mode']).isEmpty ? 'bank' : _str(m['mode']),
        reference: _str(m['reference']),
        notes: _str(m['notes']),
        attachmentUrl: _str(m['attachmentUrl']),
        createdByName: _str(m['createdByName']),
        createdAt: _dt(m['createdAt']) ?? DateTime.now(),
        status: m['status'] == 'cancelled' ? RecordStatus.cancelled : RecordStatus.active,
        cancelReason: _str(m['cancelReason']),
      );
}

class Meeting {
  Meeting({
    this.id = '',
    required this.title,
    required this.dateTime,
    this.online = false,
    this.venue = '',
    List<String>? attendeeIds,
    List<String>? agenda,
    this.discussion = '',
    List<String>? decisions,
    this.createdByName = '',
    this.updatedByName = '',
    this.createdAt,
    this.updatedAt,
  })  : attendeeIds = attendeeIds ?? [],
        agenda = agenda ?? [],
        decisions = decisions ?? [];

  String id;
  String title;
  DateTime dateTime;
  bool online;
  String venue;
  List<String> attendeeIds;
  List<String> agenda;
  String discussion;
  List<String> decisions;
  String createdByName;
  String updatedByName;
  DateTime? createdAt;
  DateTime? updatedAt;

  bool get hasMinutes => discussion.trim().isNotEmpty || decisions.isNotEmpty;
  bool get isUpcoming => dateTime.isAfter(DateTime.now()) && !hasMinutes;

  factory Meeting.fromMap(String id, Map<String, dynamic> m) => Meeting(
        id: id,
        title: _str(m['title']),
        dateTime: _dt(m['dateTime']) ?? DateTime.now(),
        online: m['online'] == true,
        venue: _str(m['venue']),
        attendeeIds: _strList(m['attendeeIds']),
        agenda: _strList(m['agenda']),
        discussion: _str(m['discussion']),
        decisions: _strList(m['decisions']),
        createdByName: _str(m['createdByName']),
        updatedByName: _str(m['updatedByName']),
        createdAt: _dt(m['createdAt']),
        updatedAt: _dt(m['updatedAt']),
      );

  Map<String, dynamic> toMap() => {
        'title': title,
        'dateTime': dateTime,
        'online': online,
        'venue': venue,
        'attendeeIds': attendeeIds,
        'agenda': agenda,
        'discussion': discussion,
        'decisions': decisions,
      };

  Meeting copy() => Meeting.fromMap(id, {
        ...toMap(),
        'createdByName': createdByName,
        'updatedByName': updatedByName,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'attendeeIds': [...attendeeIds],
        'agenda': [...agenda],
        'decisions': [...decisions],
      });
}

enum ActionStatus { open, inProgress, done }

extension ActionStatusX on ActionStatus {
  String get label => switch (this) {
        ActionStatus.open => 'Open',
        ActionStatus.inProgress => 'In progress',
        ActionStatus.done => 'Done',
      };
  String get key => switch (this) {
        ActionStatus.open => 'open',
        ActionStatus.inProgress => 'in_progress',
        ActionStatus.done => 'done',
      };
  static ActionStatus parse(String s) => switch (s) {
        'in_progress' => ActionStatus.inProgress,
        'done' => ActionStatus.done,
        _ => ActionStatus.open,
      };
}

class ActionItem {
  ActionItem({
    this.id = '',
    required this.text,
    required this.assigneeId,
    required this.assigneeName,
    this.dueDate,
    this.status = ActionStatus.open,
    this.createdAt,
  });

  String id;
  String text;
  String assigneeId;
  String assigneeName;
  DateTime? dueDate;
  ActionStatus status;
  DateTime? createdAt;

  bool get overdue =>
      status != ActionStatus.done && dueDate != null && dueDate!.isBefore(DateTime.now().subtract(const Duration(days: 1)));

  factory ActionItem.fromMap(String id, Map<String, dynamic> m) => ActionItem(
        id: id,
        text: _str(m['text']),
        assigneeId: _str(m['assigneeId']),
        assigneeName: _str(m['assigneeName']),
        dueDate: _dt(m['dueDate']),
        status: ActionStatusX.parse(_str(m['status'])),
        createdAt: _dt(m['createdAt']),
      );

  Map<String, dynamic> toMap() => {
        'text': text,
        'assigneeId': assigneeId,
        'assigneeName': assigneeName,
        'dueDate': dueDate,
        'status': status.key,
      };
}

class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.action,
    required this.entity,
    required this.summary,
    required this.actorName,
    required this.at,
  });

  final String id;
  final String action;
  final String entity;
  final String summary;
  final String actorName;
  final DateTime at;

  factory AuditEntry.fromMap(String id, Map<String, dynamic> m) => AuditEntry(
        id: id,
        action: _str(m['action']),
        entity: _str(m['entity']),
        summary: _str(m['summary']),
        actorName: _str(m['actorName']),
        at: _dt(m['at']) ?? DateTime.now(),
      );
}

/// An image picked on the device, ready to upload.
class PickedImage {
  const PickedImage(this.bytes, this.name);
  final Uint8List bytes;
  final String name;
}
