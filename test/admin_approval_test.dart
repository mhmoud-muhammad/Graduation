import 'package:dawai/core/messages.dart';
import 'package:dawai/models/app_user.dart';
import 'package:dawai/models/availability.dart';
import 'package:dawai/models/medicine.dart';
import 'package:dawai/models/pharmacy.dart';
import 'package:dawai/models/search_models.dart';
import 'package:dawai/screens/admin/accounts_screen.dart';
import 'package:dawai/screens/admin/admin_dashboard_screen.dart';
import 'package:dawai/screens/admin/pharmacy_review_screen.dart';
import 'package:dawai/screens/pharmacist/my_medicines_screen.dart';
import 'package:dawai/widgets/medicine_dates_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Pharmacy _ph(String id, ReviewStatus status) => Pharmacy(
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

const _pendingPharmacist = AppUser(
  userId: 'ph1',
  name: 'صيدلي جديد',
  email: 'ph1@example.com',
  userType: UserType.pharmacist,
  licenseNumber: 'LIC-123',
  accountStatus: ReviewStatus.pending,
);

const _normalUser = AppUser(
  userId: 'u1',
  name: 'مستخدم',
  email: 'u1@example.com',
  userType: UserType.user,
);

final users = [_admin, _pendingPharmacist, _normalUser];

void main() {
  final list = [
    _ph('1', ReviewStatus.pending),
    _ph('2', ReviewStatus.pending),
    _ph('3', ReviewStatus.approved),
    _ph('4', ReviewStatus.rejected),
  ];

  test('الصيدليات القديمة دون حقل status تُعدّ مقبولة', () {
    expect(ReviewStatus.fromValue(null), ReviewStatus.approved);
    expect(ReviewStatus.fromValue('pending'), ReviewStatus.pending);
    expect(ReviewStatus.fromValue('rejected'), ReviewStatus.rejected);
  });

  test('حساب المدير لا يظهر في شاشة إنشاء الحساب', () {
    expect(UserType.selfRegister, isNot(contains(UserType.admin)));
    expect(UserType.fromValue('admin'), UserType.admin);
  });

  testWidgets('لوحة المدير تعرض عدد الطلبات المعلقة', (tester) async {
    await tester.pumpWidget(
      _wrap(
        AdminDashboard(
          user: _admin,
          pharmaciesSource: Stream.value(list),
          usersSource: Stream.value(users),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('لوحة المدير'), findsOneWidget);
    expect(find.text('2 طلب بانتظار الموافقة'), findsOneWidget);
    expect(find.text('طلبات حسابات الصيادلة'), findsOneWidget);
  });

  testWidgets('شاشة الطلبات تعرض المعلقة فقط مع زري القبول والرفض', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        PharmacyReviewScreen(
          admin: _admin,
          list: PharmacyList.pending,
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

  testWidgets('طلب تعديل صيدلية مقبولة يظهر مع مقارنة البيانات', (
    tester,
  ) async {
    const changed = Pharmacy(
      pharmacyId: '9',
      ownerId: 'ph1',
      pharmacyName: 'صيدلية قديمة',
      latitude: 17.7,
      longitude: 33.98,
      status: ReviewStatus.approved,
      pendingChange: PharmacyChange(
        type: ChangeType.update,
        data: {
          'pharmacyName': 'صيدلية جديدة',
          'latitude': 17.7,
          'longitude': 33.98,
        },
      ),
    );
    await tester.pumpWidget(
      _wrap(
        PharmacyReviewScreen(
          admin: _admin,
          list: PharmacyList.changes,
          pharmaciesSource: Stream.value([...list, changed]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('صيدلية قديمة'), findsNWidgets(2)); // العنوان + الحالي
    expect(find.text('صيدلية جديدة'), findsOneWidget);
    expect(find.text('موافقة'), findsOneWidget);
    expect(find.text('صيدلية 3'), findsNothing);
  });

  testWidgets('طلبات حسابات الصيادلة تعرض رقم الترخيص', (tester) async {
    await tester.pumpWidget(
      _wrap(
        AccountsScreen(
          admin: _admin,
          mode: AccountsMode.pharmacistRequests,
          usersSource: Stream.value(users),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('صيدلي جديد'), findsOneWidget);
    expect(find.text('رقم الترخيص: LIC-123'), findsOneWidget);
    expect(find.text('مستخدم'), findsNothing);
  });

  testWidgets('إدارة الحسابات: حذف للمستخدمين والصيادلة وليس للمدير', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        AccountsScreen(
          admin: _admin,
          mode: AccountsMode.manage,
          usersSource: Stream.value(users),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('حذف الحساب'), findsNWidgets(2));
    expect(find.text('المدير'), findsNothing);
  });

  test('انتهاء الصلاحية', () {
    Availability a(DateTime? d) => Availability(
      availabilityId: 'x',
      medicineId: 'm',
      pharmacyId: 'p',
      price: 1,
      quantity: 1,
      expiryDate: d,
    );
    final now = DateTime(2027, 1, 10);
    expect(a(DateTime(2027, 1, 9)).isExpiredAt(now), isTrue);
    expect(a(DateTime(2027, 1, 10)).isExpiredAt(now), isFalse);
    expect(a(null).isExpiredAt(now), isFalse);
  });

  testWidgets('أدوية صيدليتي: البحث واللون الأحمر للمنتهي', (tester) async {
    StockItem item(String id, String name, DateTime expiry) => StockItem(
      Medicine(
        medicineId: id,
        tradeName: name,
        scientificName: 'Sci $name',
        pharmaceuticalForm: 'أقراص',
      ),
      Availability(
        availabilityId: 'p_$id',
        medicineId: id,
        pharmacyId: 'p',
        price: 10,
        quantity: 5,
        productionDate: DateTime(2025),
        expiryDate: expiry,
      ),
    );
    final now = DateTime.now();
    await tester.pumpWidget(
      _wrap(
        MyMedicinesScreen(
          pharmacy: _ph('p', ReviewStatus.approved),
          itemsSource: [
            item('1', 'Panadol', now.subtract(const Duration(days: 3))),
            item('2', 'Brufen', now.add(const Duration(days: 300))),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('تاريخ الإنتاج: 2025/01/01'), findsNWidgets(2));
    expect(find.textContaining('(منتهي الصلاحية)'), findsOneWidget);
    expect(find.text('الاسم التجاري: Panadol'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'bruf');
    await tester.pumpAndSettle();
    expect(find.text('الاسم التجاري: Panadol'), findsNothing);
    expect(find.text('الاسم التجاري: Brufen'), findsOneWidget);
  });

  testWidgets('تاريخ الانتهاء يجب أن يكون بعد تاريخ الإنتاج', (tester) async {
    final form = GlobalKey<FormState>();
    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: Form(
            key: form,
            child: MedicineDatesField(
              initialProduction: DateTime(2026, 5, 1),
              initialExpiry: DateTime(2026, 4, 1),
              onChanged: (_, _) {},
            ),
          ),
        ),
      ),
    );
    expect(form.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text(Msg.expiryBeforeProduction), findsOneWidget);
  });

  testWidgets('تاريخ الإنتاج لا يكون في المستقبل', (tester) async {
    final form = GlobalKey<FormState>();
    final future = DateTime.now().add(const Duration(days: 10));
    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: Form(
            key: form,
            child: MedicineDatesField(
              initialProduction: future,
              initialExpiry: future.add(const Duration(days: 700)),
              onChanged: (_, _) {},
            ),
          ),
        ),
      ),
    );
    expect(form.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text(Msg.productionInFuture), findsOneWidget);
  });
}
