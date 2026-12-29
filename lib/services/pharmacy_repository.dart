import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/pharmacy.dart';
import 'firestore_utils.dart';
import 'network_service.dart';

/// بيانات الصيدليات (FR-08): تسجيل صيدلية جديدة وتعديل بياناتها.
class PharmacyRepository {
  PharmacyRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('pharmacies');

  /// صيدليات الصيدلي (علاقة «يدير» واحد إلى متعدد).
  Stream<List<Pharmacy>> watchByOwner(String ownerId) => _col
      .where('ownerId', isEqualTo: ownerId)
      .snapshots()
      .map(
        (s) =>
            s.docs.map(Pharmacy.fromDoc).toList()
              ..sort((a, b) => a.pharmacyName.compareTo(b.pharmacyName)),
      );

  /// زر "تسجيل": حفظ صيدلية جديدة في مجموعة pharmacies بحالة
  /// «قيد المراجعة» حتى يوافق عليها مدير النظام.
  Future<Pharmacy> create(Pharmacy pharmacy) => Net.guard(() async {
    final ref = _col.doc();
    final saved = pharmacy.copyWith(pharmacyId: ref.id);
    await ref.set({
      ...saved.toOwnerMap(),
      'status': PharmacyStatus.pending.value,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return Pharmacy.fromDoc(await ref.get());
  });

  /// زر "تعديل": حفظ بيانات الصيدلية المعدلة.
  /// تعديل صيدلية مرفوضة يعيد إرسالها إلى المدير للمراجعة.
  Future<void> update(Pharmacy pharmacy, {required PharmacyStatus current}) =>
      Net.guard(
        () => _col.doc(pharmacy.pharmacyId).update({
          ...pharmacy.toOwnerMap(),
          if (current == PharmacyStatus.rejected) ...{
            'status': PharmacyStatus.pending.value,
            'rejectReason': FieldValue.delete(),
          },
        }),
      );

  // ------------------------------------------------------ مدير النظام

  /// كل الصيدليات (لوحة المدير)، الأحدث أولاً.
  Stream<List<Pharmacy>> watchAll() => _col.snapshots().map(
    (s) => s.docs.map(Pharmacy.fromDoc).toList()
      ..sort(
        (a, b) => (b.createdAt ?? b.updatedAt ?? DateTime(2000)).compareTo(
          a.createdAt ?? a.updatedAt ?? DateTime(2000),
        ),
      ),
  );

  /// قبول الصيدلية أو رفضها من قبل المدير.
  Future<void> review({
    required String pharmacyId,
    required String adminId,
    required PharmacyStatus status,
    String? reason,
  }) => Net.guard(
    () => _col.doc(pharmacyId).update({
      'status': status.value,
      'rejectReason': status == PharmacyStatus.rejected
          ? ((reason == null || reason.trim().isEmpty) ? null : reason.trim())
          : FieldValue.delete(),
      'reviewedBy': adminId,
      'reviewedAt': FieldValue.serverTimestamp(),
    }),
  );

  Future<Map<String, Pharmacy>> getByIds(Iterable<String> ids) async {
    final docs = await fetchByIds(_col, ids);
    return {for (final d in docs) d.id: Pharmacy.fromDoc(d)};
  }
}
