import 'package:cloud_firestore/cloud_firestore.dart';

/// كيان توفر الأدوية (MedicineAvailability) — مجموعة `availability`.
///
/// حلقة الوصل بين الدواء والصيدلية: السعر والكمية وتاريخ الإنتاج وتاريخ
/// انتهاء الصلاحية وتاريخ
/// آخر تحديث. كل تعديل يُحفظ أيضاً سجلاً جديداً في المجموعة الفرعية
/// `availability/{id}/history`.
/// معرّف السجل = `{pharmacyId}_{medicineId}` (سجل واحد لكل دواء في كل صيدلية).
class Availability {
  const Availability({
    required this.availabilityId,
    required this.medicineId,
    required this.pharmacyId,
    required this.price,
    required this.quantity,
    this.productionDate,
    this.expiryDate,
    this.updatedAt,
  });

  final String availabilityId;
  final String medicineId;
  final String pharmacyId;
  final double price;
  final int quantity;

  /// تاريخ إنتاج الدواء (null للسجلات القديمة).
  final DateTime? productionDate;

  /// تاريخ انتهاء صلاحية الدواء (null للسجلات القديمة قبل إضافة الحقل).
  final DateTime? expiryDate;
  final DateTime? updatedAt;

  bool get inStock => quantity > 0;

  /// منتهي الصلاحية: تاريخ الانتهاء قبل بداية اليوم الحالي.
  bool isExpiredAt(DateTime now) {
    final e = expiryDate;
    if (e == null) return false;
    return DateTime(
      e.year,
      e.month,
      e.day,
    ).isBefore(DateTime(now.year, now.month, now.day));
  }

  bool get isExpired => isExpiredAt(DateTime.now());

  /// تنتهي صلاحيته خلال [days] يوماً (ولم تنتهِ بعد).
  bool expiresSoon({int days = 30}) {
    final e = expiryDate;
    if (e == null || isExpired) return false;
    return e.difference(DateTime.now()).inDays <= days;
  }

  static String idFor(String pharmacyId, String medicineId) =>
      '${pharmacyId}_$medicineId';

  factory Availability.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return Availability(
      availabilityId: doc.id,
      medicineId: (d['medicineId'] as String?) ?? '',
      pharmacyId: (d['pharmacyId'] as String?) ?? '',
      price: (d['price'] as num?)?.toDouble() ?? 0,
      quantity: (d['quantity'] as num?)?.toInt() ?? 0,
      productionDate: (d['productionDate'] as Timestamp?)?.toDate(),
      expiryDate: (d['expiryDate'] as Timestamp?)?.toDate(),
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
    'availabilityId': availabilityId,
    'medicineId': medicineId,
    'pharmacyId': pharmacyId,
    'price': price,
    'quantity': quantity,
    if (productionDate != null)
      'productionDate': Timestamp.fromDate(productionDate!),
    if (expiryDate != null) 'expiryDate': Timestamp.fromDate(expiryDate!),
    'updatedAt': FieldValue.serverTimestamp(),
  };
}
