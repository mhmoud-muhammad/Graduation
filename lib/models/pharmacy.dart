import 'package:cloud_firestore/cloud_firestore.dart';

import 'review_status.dart';

export 'review_status.dart';

/// نوع الطلب الذي يرسله الصيدلي على صيدلية مقبولة.
enum ChangeType {
  update('update', 'طلب تعديل'),
  delete('delete', 'طلب حذف');

  const ChangeType(this.value, this.label);
  final String value;
  final String label;

  static ChangeType fromValue(String? v) =>
      v == ChangeType.delete.value ? ChangeType.delete : ChangeType.update;
}

/// طلب تعديل أو حذف صيدلية مقبولة، ينتظر موافقة المدير.
/// تبقى البيانات الحالية ظاهرة للمستخدمين حتى يوافق المدير على الطلب.
class PharmacyChange {
  const PharmacyChange({required this.type, this.data, this.requestedAt});

  final ChangeType type;

  /// البيانات الجديدة المقترحة (لطلب التعديل فقط).
  final Map<String, dynamic>? data;
  final DateTime? requestedAt;

  static PharmacyChange? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final m = Map<String, dynamic>.from(raw);
    return PharmacyChange(
      type: ChangeType.fromValue(m['type'] as String?),
      data: m['data'] is Map ? Map<String, dynamic>.from(m['data']) : null,
      requestedAt: (m['requestedAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// كيان الصيدليات (Pharmacies) — مجموعة `pharmacies/{pharmacyId}`.
///
/// علاقة «يدير» واحد إلى متعدد: الصيدلي الواحد قد يدير أكثر من صيدلية،
/// وكل صيدلية يملكها صيدلي واحد يحدده الحقل [ownerId].
/// علاقة «يراجع»: مدير النظام يقبل تسجيل الصيدلية أو يرفضه ([status])،
/// ويوافق على طلبات تعديلها أو حذفها ([pendingChange]).
class Pharmacy {
  const Pharmacy({
    required this.pharmacyId,
    required this.ownerId,
    required this.pharmacyName,
    required this.latitude,
    required this.longitude,
    this.address,
    this.phone,
    this.status = ReviewStatus.pending,
    this.rejectReason,
    this.pendingChange,
    this.changeRejectReason,
    this.reviewedBy,
    this.reviewedAt,
    this.createdAt,
    this.updatedAt,
  });

  final String pharmacyId;
  final String ownerId;
  final String pharmacyName;
  final String? address;
  final String? phone;
  final double latitude;
  final double longitude;
  final ReviewStatus status;

  /// سبب رفض تسجيل الصيدلية (يظهر للصيدلي).
  final String? rejectReason;

  /// طلب تعديل أو حذف ينتظر موافقة المدير.
  final PharmacyChange? pendingChange;

  /// سبب رفض آخر طلب تعديل أو حذف.
  final String? changeRejectReason;

  /// معرّف المدير الذي راجع آخر طلب.
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isApproved => status == ReviewStatus.approved;
  bool get hasPendingChange => pendingChange != null;

  factory Pharmacy.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return Pharmacy(
      pharmacyId: doc.id,
      ownerId: (d['ownerId'] as String?) ?? '',
      pharmacyName: (d['pharmacyName'] as String?) ?? '',
      address: d['address'] as String?,
      phone: d['phone'] as String?,
      latitude: (d['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (d['longitude'] as num?)?.toDouble() ?? 0,
      status: ReviewStatus.fromValue(d['status'] as String?),
      rejectReason: d['rejectReason'] as String?,
      pendingChange: PharmacyChange.fromMap(d['pendingChange']),
      changeRejectReason: d['changeRejectReason'] as String?,
      reviewedBy: d['reviewedBy'] as String?,
      reviewedAt: (d['reviewedAt'] as Timestamp?)?.toDate(),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Pharmacy copyWith({String? pharmacyId}) => Pharmacy(
    pharmacyId: pharmacyId ?? this.pharmacyId,
    ownerId: ownerId,
    pharmacyName: pharmacyName,
    address: address,
    phone: phone,
    latitude: latitude,
    longitude: longitude,
    status: status,
    rejectReason: rejectReason,
    pendingChange: pendingChange,
    changeRejectReason: changeRejectReason,
    reviewedBy: reviewedBy,
    reviewedAt: reviewedAt,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );

  /// الحقول التي يحددها الصيدلي (الاسم والعنوان والهاتف والموقع).
  Map<String, dynamic> editableFields() => {
    'pharmacyName': pharmacyName.trim(),
    'address': _nullIfEmpty(address),
    'phone': _nullIfEmpty(phone),
    'latitude': latitude,
    'longitude': longitude,
  };

  /// بيانات الصيدلية التي يكتبها الصيدلي مباشرة (التسجيل، أو تعديل صيدلية
  /// لم تُقبل بعد). لا تتضمن حقول المراجعة؛ يكتبها المدير وحده.
  Map<String, dynamic> toOwnerMap() => {
    'pharmacyId': pharmacyId,
    'ownerId': ownerId,
    ...editableFields(),
    'updatedAt': FieldValue.serverTimestamp(),
  };

  static String? _nullIfEmpty(String? s) =>
      (s == null || s.trim().isEmpty) ? null : s.trim();
}
