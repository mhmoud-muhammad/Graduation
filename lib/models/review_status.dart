import 'package:flutter/material.dart';

/// حالة المراجعة من مدير النظام: تُستخدم لحساب الصيدلي ولتسجيل الصيدلية.
enum ReviewStatus {
  pending('pending', 'قيد المراجعة', Icons.hourglass_top, Color(0xFFB26A00)),
  approved('approved', 'مقبولة', Icons.verified, Color(0xFF2E9E4F)),
  rejected('rejected', 'مرفوضة', Icons.block, Color(0xFFC62828));

  const ReviewStatus(this.value, this.label, this.icon, this.color);
  final String value;
  final String label;
  final IconData icon;
  final Color color;

  /// الوصف بصيغة المذكّر (للحسابات).
  String get accountLabel => switch (this) {
    ReviewStatus.pending => 'قيد المراجعة',
    ReviewStatus.approved => 'مقبول',
    ReviewStatus.rejected => 'مرفوض',
  };

  /// البيانات المسجلة قبل إضافة ميزة الموافقة ليس لها حقل حالة،
  /// فتُعامل كبيانات مقبولة.
  static ReviewStatus fromValue(String? v) => ReviewStatus.values.firstWhere(
    (s) => s.value == v,
    orElse: () => ReviewStatus.approved,
  );
}
