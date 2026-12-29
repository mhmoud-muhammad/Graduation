import 'package:dawai/models/app_user.dart';
import 'package:dawai/models/pharmacy.dart';
import 'package:dawai/screens/admin/admin_dashboard_screen.dart';
import 'package:dawai/screens/admin/pharmacy_review_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Pharmacy _ph(String id, PharmacyStatus status) => Pharmacy(
  pharmacyId: id,
  ownerId: 'owner-$id',
  pharmacyName: 'صيدلية $id',
  latitude: 17.7,
  longitude: 33.98,
  status: status,
);

const _admin = AppUser(
  userId: 'admin1',
  name: 'المدير',
  email: 'admin@example.com',
  userType: UserType.admin,
);

Widget _wrap(Widget child) => MaterialApp(
  home: Directionality(textDirection: TextDirection.rtl, child: child),
);

void main() {
  final list = [
    _ph('1', PharmacyStatus.pending),
    _ph('2', PharmacyStatus.pending),
    _ph('3', PharmacyStatus.approved),
    _ph('4', PharmacyStatus.rejected),
  ];

  test('الصيدليات القديمة دون حقل status تُعدّ مقبولة', () {
    expect(PharmacyStatus.fromValue(null), PharmacyStatus.approved);
    expect(PharmacyStatus.fromValue('pending'), PharmacyStatus.pending);
    expect(PharmacyStatus.fromValue('rejected'), PharmacyStatus.rejected);
  });

  test('حساب المدير لا يظهر في شاشة إنشاء الحساب', () {
    expect(UserType.selfRegister, isNot(contains(UserType.admin)));
    expect(UserType.fromValue('admin'), UserType.admin);
  });

  testWidgets('لوحة المدير تعرض عدد الطلبات المعلقة', (tester) async {
    await tester.pumpWidget(
      _wrap(
        AdminDashboard(user: _admin, pharmaciesSource: Stream.value(list)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('لوحة المدير'), findsOneWidget);
    expect(find.text('2 طلب بانتظار الموافقة'), findsOneWidget);
  });

  testWidgets('شاشة الطلبات تعرض المعلقة فقط مع زري القبول والرفض', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        PharmacyReviewScreen(
          admin: _admin,
          status: PharmacyStatus.pending,
          pharmaciesSource: Stream.value(list),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('صيدلية 1'), findsOneWidget);
    expect(find.text('صيدلية 2'), findsOneWidget);
    expect(find.text('صيدلية 3'), findsNothing);
    expect(find.text('قبول'), findsNWidgets(2));
    expect(find.text('رفض'), findsNWidgets(2));
  });
}
