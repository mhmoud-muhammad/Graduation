import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_user.dart';
import 'firestore_utils.dart';
import 'network_service.dart';
import 'pharmacy_repository.dart';

class UserRepository {
  UserRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col => _db.collection('users');

  /// الحسابات التي حذفها المدير (يُمنع إعادة استخدامها ويُعرض لصاحبها سبب
  /// عدم الدخول).
  CollectionReference<Map<String, dynamic>> get _deleted =>
      _db.collection('deletedAccounts');

  Future<void> create(AppUser user) =>
      _col.doc(user.userId).set(user.toCreateMap());

  Stream<AppUser?> watch(String uid) => _col
      .doc(uid)
      .snapshots()
      .map((s) => s.exists ? AppUser.fromDoc(s) : null);

  /// هل حذف المدير هذا الحساب؟
  Future<bool> isDeleted(String uid) async =>
      (await _deleted.doc(uid).get()).exists;

  /// إعادة إرسال حساب الصيدلي المرفوض للمراجعة برقم ترخيص (مصحّح).
  Future<void> resubmit(String uid, String licenseNumber) => Net.guard(
    () => _col.doc(uid).update({
      'licenseNumber': licenseNumber.trim(),
      'accountStatus': ReviewStatus.pending.value,
      'rejectReason': FieldValue.delete(),
    }),
  );

  // ------------------------------------------------------ مدير النظام

  /// بيانات أصحاب الصيدليات (تسمح بها قواعد الأمان للمدير).
  Future<Map<String, AppUser>> getByIds(Iterable<String> ids) async {
    final docs = await fetchByIds(_col, ids);
    return {for (final d in docs) d.id: AppUser.fromDoc(d)};
  }

  /// كل الحسابات، الأحدث أولاً.
  Stream<List<AppUser>> watchAll() => _col.snapshots().map(
    (s) => s.docs.map(AppUser.fromDoc).toList()
      ..sort(
        (a, b) => (b.createdAt ?? DateTime(2000)).compareTo(
          a.createdAt ?? DateTime(2000),
        ),
      ),
  );

  /// قبول حساب الصيدلي أو رفضه (مرة واحدة عند إنشاء الحساب).
  Future<void> reviewAccount({
    required String uid,
    required String adminId,
    required ReviewStatus status,
    String? reason,
  }) => Net.guard(
    () => _col.doc(uid).update({
      'accountStatus': status.value,
      'rejectReason': status == ReviewStatus.rejected
          ? ((reason == null || reason.trim().isEmpty) ? null : reason.trim())
          : FieldValue.delete(),
      'reviewedBy': adminId,
      'reviewedAt': FieldValue.serverTimestamp(),
    }),
  );

  /// حذف حساب مستخدم أو صيدلي: يُحذف سجله من users (ومع الصيدلي صيدلياته
  /// وسجلات توفر أدويتها)، ويُسجَّل في deletedAccounts فلا يستطيع الدخول.
  ///
  /// ملاحظة: حذف سجل الدخول نفسه من Firebase Authentication يحتاج
  /// Firebase Admin SDK (Cloud Functions)، لذلك يُمنع الحساب من الدخول هنا.
  Future<void> deleteAccount(
    AppUser user, {
    required String adminId,
    required PharmacyRepository pharmacies,
  }) => Net.guard(() async {
    if (user.isPharmacist) {
      final owned = await _db
          .collection('pharmacies')
          .where('ownerId', isEqualTo: user.userId)
          .get(serverOnly);
      for (final p in owned.docs) {
        await pharmacies.deleteWithStock(p.id);
      }
    }
    final batch = _db.batch()
      ..set(_deleted.doc(user.userId), {
        'userId': user.userId,
        'email': user.email,
        'userType': user.userType.value,
        'deletedBy': adminId,
        'deletedAt': FieldValue.serverTimestamp(),
      })
      ..delete(_col.doc(user.userId));
    await batch.commit();
  });
}
