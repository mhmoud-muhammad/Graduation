import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// حالة طلب تسجيل الصيدلية: لا تظهر الصيدلية للمستخدمين ولا يستطيع
/// صاحبها إضافة أدوية إليها إلا بعد موافقة مدير النظام.
enum PharmacyStatus {
  pending('pending', 'قيد المراجعة', Icons.hourglass_top, Color(0xFFB26A00)),
  approved('approved', 'مقبولة', Icons.verified, Color(0xFF2E9E4F)),
  rejected('rejected', 'مرفوضة', Icons.block, Color(0xFFC62828));

  const PharmacyStatus(this.value, this.label, this.icon, this.color);
  final String value;
  final String label;
  final IconData icon;
  final Color color;

  /// الصيدليات المسجلة قبل إضافة ميزة الموافقة ليس لها حقل status،
  /// فتُعامل كصيدليات مقبولة.
  static PharmacyStatus fromValue(String? v) => PharmacyStatus.values
      .firstWhere((s) => s.value == v, orElse: () => PharmacyStatus.approved);
}

/// كيان الصيدليات (Pharmacies) — مجموعة `pharmacies/{pharmacyId}`.
///
/// علاقة «يدير» واحد إلى متعدد: الصيدلي الواحد قد يدير أكثر من صيدلية،
/// وكل صيدلية يملكها صيدلي واحد يحدده الحقل [ownerId].
/// علاقة «يراجع»: مدير النظام يقبل الصيدلية أو يرفضها ([status]).
class Pharmacy {
  const Pharmacy({
    required this.pharmacyId,
    required this.ownerId,
    required this.pharmacyName,
    required this.latitude,
    required this.longitude,
    this.address,
    this.phone,
    this.status = PharmacyStatus.pending,
    this.rejectReason,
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
  final PharmacyStatus status;

  /// سبب الرفض الذي كتبه المدير (يظهر للصيدلي).
  final String? rejectReason;

  /// معرّف المدير الذي راجع الطلب.
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isApproved => status == PharmacyStatus.approved;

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
      status: PharmacyStatus.fromValue(d['status'] as String?),
      rejectReason: d['rejectReason'] as String?,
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
    reviewedBy: reviewedBy,
    reviewedAt: reviewedAt,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );

  /// بيانات الصيدلية التي يكتبها الصيدلي (التسجيل والتعديل).
  /// لا تتضمن حقول المراجعة؛ يكتبها المدير وحده.
  Map<String, dynamic> toOwnerMap() => {
    'pharmacyId': pharmacyId,
    'ownerId': ownerId,
    'pharmacyName': pharmacyName.trim(),
    'address': _nullIfEmpty(address),
    'phone': _nullIfEmpty(phone),
    'latitude': latitude,
    'longitude': longitude,
    'updatedAt': FieldValue.serverTimestamp(),
  };

  static String? _nullIfEmpty(String? s) =>
      (s == null || s.trim().isEmpty) ? null : s.trim();
}
