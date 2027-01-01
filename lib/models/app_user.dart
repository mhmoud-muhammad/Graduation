import 'package:cloud_firestore/cloud_firestore.dart';

import 'review_status.dart';

export 'review_status.dart';

/// نوع الحساب: مستخدم عادي أو صيدلي أو مدير النظام.
///
/// حساب المدير لا يُنشأ من شاشة التسجيل؛ يُعيَّن يدوياً من Firebase Console
/// بتغيير الحقل userType إلى admin.
enum UserType {
  user('user', 'مستخدم'),
  pharmacist('pharmacist', 'صيدلي'),
  admin('admin', 'مدير النظام');

  const UserType(this.value, this.label);
  final String value;
  final String label;

  /// الأنواع المتاحة في شاشة إنشاء الحساب.
  static const selfRegister = [UserType.user, UserType.pharmacist];

  static UserType fromValue(String? v) => UserType.values.firstWhere(
    (t) => t.value == v,
    orElse: () => UserType.user,
  );
}

/// كيان المستخدمين (Users) — مجموعة `users/{userId}`.
///
/// لا تُخزَّن كلمة المرور هنا؛ تتولاها Firebase Authentication (NFR-03).
/// حساب الصيدلي يحمل رقم الترخيص ويحتاج موافقة المدير مرة واحدة
/// ([accountStatus])؛ حسابات المستخدمين العاديين مقبولة مباشرة.
class AppUser {
  const AppUser({
    required this.userId,
    required this.name,
    required this.email,
    required this.userType,
    this.phone,
    this.licenseNumber,
    this.accountStatus = ReviewStatus.approved,
    this.rejectReason,
    this.createdAt,
  });

  final String userId;
  final String name;
  final String email;
  final String? phone;
  final UserType userType;

  /// رقم ترخيص مزاولة مهنة الصيدلة (للصيدلي فقط).
  final String? licenseNumber;

  /// حالة الحساب: الصيدلي يبدأ «قيد المراجعة» حتى يوافق المدير.
  final ReviewStatus accountStatus;

  /// سبب رفض حساب الصيدلي (يظهر له).
  final String? rejectReason;
  final DateTime? createdAt;

  bool get isPharmacist => userType == UserType.pharmacist;
  bool get isAdmin => userType == UserType.admin;
  bool get isApproved => accountStatus == ReviewStatus.approved;

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return AppUser(
      userId: doc.id,
      name: (d['name'] as String?) ?? '',
      email: (d['email'] as String?) ?? '',
      phone: d['phone'] as String?,
      userType: UserType.fromValue(d['userType'] as String?),
      licenseNumber: d['licenseNumber'] as String?,
      accountStatus: ReviewStatus.fromValue(d['accountStatus'] as String?),
      rejectReason: d['rejectReason'] as String?,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toCreateMap() => {
    'userId': userId,
    'name': name,
    'email': email,
    'phone': (phone == null || phone!.isEmpty) ? null : phone,
    'userType': userType.value,
    if (userType == UserType.pharmacist) 'licenseNumber': licenseNumber,
    'accountStatus': userType == UserType.pharmacist
        ? ReviewStatus.pending.value
        : ReviewStatus.approved.value,
    'createdAt': FieldValue.serverTimestamp(),
  };
}
