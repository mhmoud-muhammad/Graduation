// ignore_for_file: invalid_use_of_visible_for_testing_member
// يولّد صور الشاشات الجديدة للبحث المكتوب (لا يعمل ضمن flutter test العادي):
//   flutter test tool/screenshots/screens_test.dart --update-goldens
// الصور تُحفظ في tool/screenshots/out/.
import 'dart:io';

import 'package:dawai/core/app_theme.dart';
import 'package:dawai/models/app_user.dart';
import 'package:dawai/models/availability.dart';
import 'package:dawai/models/medicine.dart';
import 'package:dawai/models/pharmacy.dart';
import 'package:dawai/models/search_models.dart';
import 'package:dawai/screens/admin/accounts_screen.dart';
import 'package:dawai/screens/admin/admin_dashboard_screen.dart';
import 'package:dawai/screens/admin/pharmacy_review_screen.dart';
import 'package:dawai/screens/auth/register_screen.dart';
import 'package:dawai/screens/pharmacist/account_status_screen.dart';
import 'package:dawai/screens/pharmacist/add_medicine_screen.dart';
import 'package:dawai/screens/pharmacist/dashboard_screen.dart';
import 'package:dawai/screens/pharmacist/my_medicines_screen.dart';
import 'package:dawai/screens/pharmacist/pharmacy_info_screen.dart';
import 'package:dawai/screens/pharmacist/update_medicine_screen.dart';
import 'package:dawai/widgets/app_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      loader.addFont(
        Future.value(ByteData.sublistView(File(f).readAsBytesSync())),
      );
    }
    await loader.load();
  }

  await family('Cairo', [
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'])
      'assets/fonts/Cairo-$w.ttf',
  ]);
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ??
      File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.path;
  await family('MaterialIcons', [
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
}

Widget _app(Widget home) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: AppTheme.light(),
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar'), Locale('en')],
  localizationsDelegates: const [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: home,
);

const _admin = AppUser(
  userId: 'ad',
  name: 'مدير النظام',
  email: 'admin@dawai.app',
  userType: UserType.admin,
);
const _pharmacist = AppUser(
  userId: 'ph',
  name: 'أحمد محمد علي',
  email: 'ahmed@dawai.app',
  phone: '0912345678',
  userType: UserType.pharmacist,
  licenseNumber: 'SD-PH-20451',
  accountStatus: ReviewStatus.pending,
);
final _users = [
  _admin,
  _pharmacist,
  const AppUser(
    userId: 'ph2',
    name: 'سارة عثمان',
    email: 'sara@dawai.app',
    userType: UserType.pharmacist,
    licenseNumber: 'SD-PH-18830',
  ),
  const AppUser(
    userId: 'u1',
    name: 'محمد الطيب',
    email: 'mohamed@dawai.app',
    phone: '0991234567',
    userType: UserType.user,
  ),
];

Pharmacy _ph(
  String id,
  String name,
  ReviewStatus st, {
  PharmacyChange? change,
  String? reason,
}) => Pharmacy(
  pharmacyId: id,
  ownerId: 'ph2',
  pharmacyName: name,
  address: 'عطبرة - السوق الكبير',
  phone: '0912000111',
  latitude: 17.7022,
  longitude: 33.9864,
  status: st,
  pendingChange: change,
  rejectReason: reason,
  createdAt: DateTime(2027, 1, 2, 10, 30),
);

final _pharmacies = [
  _ph('1', 'صيدلية الشفاء', ReviewStatus.pending),
  _ph('2', 'صيدلية النيل', ReviewStatus.pending),
  _ph(
    '3',
    'صيدلية الأمل',
    ReviewStatus.approved,
    change: PharmacyChange(
      type: ChangeType.update,
      requestedAt: DateTime(2027, 1, 3, 9),
      data: const {
        'pharmacyName': 'صيدلية الأمل الجديدة',
        'address': 'عطبرة - حي السكة حديد',
        'phone': '0912000111',
        'latitude': 17.7022,
        'longitude': 33.9864,
      },
    ),
  ),
  _ph(
    '4',
    'صيدلية الرحمة',
    ReviewStatus.approved,
    change: PharmacyChange(
      type: ChangeType.delete,
      requestedAt: DateTime(2027, 1, 3, 11),
    ),
  ),
  _ph('5', 'صيدلية المدينة', ReviewStatus.rejected, reason: 'الموقع غير صحيح'),
];

StockItem _item(
  String id,
  String trade,
  String sci,
  String form,
  double price,
  int qty,
  DateTime exp,
) => StockItem(
  Medicine(
    medicineId: id,
    tradeName: trade,
    scientificName: sci,
    pharmaceuticalForm: form,
  ),
  Availability(
    availabilityId: 'p_$id',
    medicineId: id,
    pharmacyId: 'p',
    price: price,
    quantity: qty,
    expiryDate: exp,
  ),
);

void main() {
  setUpAll(() async {
    await _loadFonts();
    // خرائط Google لا تعمل خارج الجهاز؛ تظهر خلفية بدلاً منها.
    debugMapPreview = (_) => const ColoredBox(
      color: Color(0xFFE3EDE3),
      child: Center(
        child: Icon(Icons.location_on, color: Color(0xFFD93025), size: 48),
      ),
    );
  });

  Future<void> shot(
    WidgetTester tester,
    String name,
    Widget screen, {
    Future<void> Function(WidgetTester)? before,
  }) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    final scale = double.tryParse(
      Platform.environment['SHOT_TEXT_SCALE'] ?? '',
    );
    if (scale != null) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      tester.view.padding = const FakeViewPadding(top: 110, bottom: 60);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(screen));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pumpAndSettle();
    if (before != null) await before(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/$name.png'),
    );
  }

  final now = DateTime.now();
  final approvedPharmacy = _ph('p', 'صيدلية الشفاء', ReviewStatus.approved);
  final stock = [
    _item(
      '1',
      'Panadol',
      'Paracetamol',
      'أقراص',
      15,
      40,
      now.subtract(const Duration(days: 20)),
    ),
    _item(
      '2',
      'Brufen',
      'Ibuprofen',
      'أقراص',
      25,
      12,
      now.add(const Duration(days: 18)),
    ),
    _item(
      '3',
      'Augmentin',
      'Amoxicillin + Clavulanate',
      'شراب',
      60,
      8,
      now.add(const Duration(days: 400)),
    ),
  ];

  testWidgets(
    '01 register pharmacist',
    (t) => shot(
      t,
      '01_register_pharmacist',
      const RegisterScreen(),
      before: (t) async {
        await t.tap(find.text('صيدلي'));
        await t.pumpAndSettle();
        await t.drag(find.byType(Scrollable).first, const Offset(0, -350));
        await t.pumpAndSettle();
      },
    ),
  );
  testWidgets(
    '02 account pending',
    (t) => shot(
      t,
      '02_pharmacist_account_pending',
      const AccountStatusScreen(user: _pharmacist),
    ),
  );
  testWidgets(
    '03 pharmacist dashboard',
    (t) => shot(
      t,
      '03_pharmacist_dashboard_pending',
      PharmacistDashboard(
        user: _pharmacist,
        pharmaciesSource: Stream.value([
          _ph('p', 'صيدلية الشفاء', ReviewStatus.pending),
        ]),
      ),
    ),
  );
  testWidgets(
    '04 add medicine',
    (t) => shot(
      t,
      '04_add_medicine_expiry',
      AddMedicineScreen(pharmacy: approvedPharmacy),
    ),
  );
  testWidgets(
    '05 update medicine',
    (t) => shot(
      t,
      '05_update_medicine_expiry',
      UpdateMedicineScreen(pharmacy: approvedPharmacy, initial: stock[1]),
      before: (t) async {
        await t.drag(find.byType(Scrollable).first, const Offset(0, -420));
        await t.pumpAndSettle();
      },
    ),
  );
  testWidgets(
    '06 my medicines',
    (t) => shot(
      t,
      '06_my_medicines_search_expiry',
      MyMedicinesScreen(pharmacy: approvedPharmacy, itemsSource: stock),
    ),
  );
  testWidgets(
    '07 admin dashboard',
    (t) => shot(
      t,
      '07_admin_dashboard',
      AdminDashboard(
        user: _admin,
        pharmaciesSource: Stream.value(_pharmacies),
        usersSource: Stream.value(_users),
      ),
    ),
  );
  testWidgets(
    '08 pharmacist requests',
    (t) => shot(
      t,
      '08_admin_pharmacist_accounts',
      AccountsScreen(
        admin: _admin,
        mode: AccountsMode.pharmacistRequests,
        usersSource: Stream.value(_users),
      ),
    ),
  );
  testWidgets(
    '09 pharmacy requests',
    (t) => shot(
      t,
      '09_admin_pharmacy_requests',
      PharmacyReviewScreen(
        admin: _admin,
        list: PharmacyList.pending,
        pharmaciesSource: Stream.value(_pharmacies),
        ownersSource: {for (final u in _users) u.userId: u},
      ),
    ),
  );
  testWidgets(
    '10 change requests',
    (t) => shot(
      t,
      '10_admin_change_requests',
      PharmacyReviewScreen(
        admin: _admin,
        list: PharmacyList.changes,
        pharmaciesSource: Stream.value(_pharmacies),
        ownersSource: {for (final u in _users) u.userId: u},
      ),
    ),
  );
  testWidgets(
    '11 accounts',
    (t) => shot(
      t,
      '11_admin_manage_accounts',
      AccountsScreen(
        admin: _admin,
        mode: AccountsMode.manage,
        usersSource: Stream.value(_users),
      ),
    ),
  );
  testWidgets(
    '12 pharmacy info',
    (t) => shot(
      t,
      '12_pharmacy_info_delete',
      PharmacyInfoScreen(
        owner: _pharmacist,
        pharmacy: _ph('p', 'صيدلية الشفاء', ReviewStatus.approved),
      ),
      before: (t) async {
        await t.drag(find.byType(Scrollable).first, const Offset(0, -900));
        await t.pumpAndSettle();
      },
    ),
  );
  testWidgets(
    '13 pharmacy info top',
    (t) => shot(
      t,
      '13_pharmacy_info_top',
      PharmacyInfoScreen(
        owner: _pharmacist,
        pharmacy: _ph('p', 'صيدلية الشفاء', ReviewStatus.approved),
      ),
    ),
  );
  testWidgets(
    '14 pharmacy info new',
    (t) => shot(
      t,
      '14_pharmacy_info_new',
      const PharmacyInfoScreen(owner: _pharmacist),
    ),
  );
}
