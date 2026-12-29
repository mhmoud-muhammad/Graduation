import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_user.dart';
import 'firestore_utils.dart';

class UserRepository {
  UserRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col => _db.collection('users');

  Future<void> create(AppUser user) =>
      _col.doc(user.userId).set(user.toCreateMap());

  Stream<AppUser?> watch(String uid) => _col
      .doc(uid)
      .snapshots()
      .map((s) => s.exists ? AppUser.fromDoc(s) : null);

  /// بيانات أصحاب الصيدليات (للوحة المدير فقط؛ تسمح بها قواعد الأمان للمدير).
  Future<Map<String, AppUser>> getByIds(Iterable<String> ids) async {
    final docs = await fetchByIds(_col, ids);
    return {for (final d in docs) d.id: AppUser.fromDoc(d)};
  }
}
