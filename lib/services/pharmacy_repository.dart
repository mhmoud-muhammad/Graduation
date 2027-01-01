import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/pharmacy.dart';
import 'firestore_utils.dart';
import 'network_service.dart';

/// بيانات الصيدليات (FR-08): تسجيل صيدلية جديدة وتعديلها وحذفها، مع موافقة
/// مدير النظام على كل تسجيل جديد وعلى تعديل الصيدلية المقبولة أو حذفها.
class PharmacyRepository {
  PharmacyRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('pharmacies');
  CollectionReference<Map<String, dynamic>> get _availability =>
      _db.collection('availability');

  /// صيدليات الصيدلي (علاقة «يدير» واحد إلى متعدد).
  Stream<List<Pharmacy>> watchByOwner(String ownerId) => _col
      .where('ownerId', isEqualTo: ownerId)
      .snapshots()
      .map(
        (s) =>
            s.docs.map(Pharmacy.fromDoc).toList()
              ..sort((a, b) => a.pharmacyName.compareTo(b.pharmacyName)),
      );

  /// زر "تسجيل": حفظ صيدلية جديدة بحالة «قيد المراجعة» حتى يوافق المدير.
  Future<Pharmacy> create(Pharmacy pharmacy) => Net.guard(() async {
    final ref = _col.doc();
    final saved = pharmacy.copyWith(pharmacyId: ref.id);
    await ref.set({
      ...saved.toOwnerMap(),
      'status': ReviewStatus.pending.value,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return Pharmacy.fromDoc(await ref.get());
  });

  /// زر "تعديل".
  /// - صيدلية مقبولة: يُرسل «طلب تعديل» للمدير وتبقى البيانات الحالية ظاهرة
  ///   حتى الموافقة. تعيد true في هذه الحالة.
  /// - صيدلية لم تُقبل بعد: تُعدّل مباشرة (المرفوضة تعود للمراجعة).
  Future<bool> update(Pharmacy edited, {required Pharmacy current}) =>
      Net.guard(() async {
        final ref = _col.doc(current.pharmacyId);
        if (current.isApproved) {
          await ref.update({
            'pendingChange': {
              'type': ChangeType.update.value,
              'data': edited.editableFields(),
              'requestedAt': FieldValue.serverTimestamp(),
            },
            'changeRejectReason': FieldValue.delete(),
          });
          return true;
        }
        await ref.update({
          ...edited.toOwnerMap(),
          if (current.status == ReviewStatus.rejected) ...{
            'status': ReviewStatus.pending.value,
            'rejectReason': FieldValue.delete(),
          },
        });
        return false;
      });

  /// زر "حذف".
  /// - صيدلية مقبولة: يُرسل «طلب حذف» للمدير. تعيد true في هذه الحالة.
  /// - صيدلية لم تُقبل بعد: تُحذف مباشرة مع سجلات توفر أدويتها.
  Future<bool> delete(Pharmacy p) => Net.guard(() async {
    if (p.isApproved) {
      await _col.doc(p.pharmacyId).update({
        'pendingChange': {
          'type': ChangeType.delete.value,
          'requestedAt': FieldValue.serverTimestamp(),
        },
        'changeRejectReason': FieldValue.delete(),
      });
      return true;
    }
    await deleteWithStock(p.pharmacyId);
    return false;
  });

  /// سحب طلب التعديل أو الحذف قبل أن يراجعه المدير.
  Future<void> cancelChange(String pharmacyId) => Net.guard(
    () => _col.doc(pharmacyId).update({'pendingChange': FieldValue.delete()}),
  );

  /// حذف الصيدلية وكل سجلات توفر الأدوية المرتبطة بها.
  Future<void> deleteWithStock(String pharmacyId) async {
    final stock = await _availability
        .where('pharmacyId', isEqualTo: pharmacyId)
        .get(serverOnly);
    for (final part in chunked(stock.docs, 400)) {
      final batch = _db.batch();
      for (final d in part) {
        batch.delete(d.reference);
      }
      await batch.commit();
    }
    await _col.doc(pharmacyId).delete();
  }

  Future<Map<String, Pharmacy>> getByIds(Iterable<String> ids) async {
    final docs = await fetchByIds(_col, ids);
    return {for (final d in docs) d.id: Pharmacy.fromDoc(d)};
  }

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

  /// قبول تسجيل الصيدلية أو رفضه.
  Future<void> review({
    required String pharmacyId,
    required String adminId,
    required ReviewStatus status,
    String? reason,
  }) => Net.guard(
    () => _col.doc(pharmacyId).update({
      'status': status.value,
      'rejectReason': status == ReviewStatus.rejected
          ? _clean(reason)
          : FieldValue.delete(),
      'reviewedBy': adminId,
      'reviewedAt': FieldValue.serverTimestamp(),
    }),
  );

  /// الموافقة على طلب التعديل (تطبيق البيانات الجديدة) أو طلب الحذف.
  Future<void> approveChange(Pharmacy p, {required String adminId}) =>
      Net.guard(() async {
        final change = p.pendingChange!;
        if (change.type == ChangeType.delete) {
          await deleteWithStock(p.pharmacyId);
          return;
        }
        await _col.doc(p.pharmacyId).update({
          ...?change.data,
          'pendingChange': FieldValue.delete(),
          'changeRejectReason': FieldValue.delete(),
          'reviewedBy': adminId,
          'reviewedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });

  /// رفض طلب التعديل أو الحذف؛ تبقى الصيدلية كما هي.
  Future<void> rejectChange(
    Pharmacy p, {
    required String adminId,
    String? reason,
  }) => Net.guard(
    () => _col.doc(p.pharmacyId).update({
      'pendingChange': FieldValue.delete(),
      'changeRejectReason': _clean(reason) ?? 'رُفض الطلب',
      'reviewedBy': adminId,
      'reviewedAt': FieldValue.serverTimestamp(),
    }),
  );

  static String? _clean(String? s) =>
      (s == null || s.trim().isEmpty) ? null : s.trim();
}
