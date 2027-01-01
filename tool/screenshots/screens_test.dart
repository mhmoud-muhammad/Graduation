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
import 'package:dawai/screens/auth/auth_gate.dart';
import 'package:dawai/screens/auth/login_screen.dart';
import 'package:dawai/screens/auth/logout.dart';
import 'package:dawai/screens/user/search_flow.dart';
import 'package:dawai/services/search_service.dart';
import 'package:dawai/screens/auth/register_screen.dart';
import 'package:dawai/screens/user/home_screen.dart';
import 'package:dawai/screens/user/image_search_screen.dart';
import 'package:dawai/screens/user/map_screen.dart';
import 'package:dawai/screens/user/search_results_screen.dart';
import 'package:dawai/screens/user/text_search_screen.dart';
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
    bool settle = true,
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
    if (!settle) {
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await tester.pump(const Duration(milliseconds: 300));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('out/$name.png'),
      );
      return;
    }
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

  // بقية شاشات التطبيق (المستخدم وتسجيل الدخول والحالات الأخرى).
  PharmacyOffer offer(
    String id,
    String name,
    double price,
    int qty,
    double km,
  ) => PharmacyOffer(
    pharmacy: _ph(id, name, ReviewStatus.approved),
    availability: Availability(
      availabilityId: '${id}_1',
      medicineId: '1',
      pharmacyId: id,
      price: price,
      quantity: qty,
      expiryDate: now.add(const Duration(days: 300)),
      updatedAt: now.subtract(const Duration(hours: 3)),
    ),
    distanceKm: km,
  );
  final offers = [
    offer('a', 'صيدلية الشفاء', 15, 40, 0.8),
    offer('b', 'صيدلية النيل', 17, 12, 1.6),
    offer('c', 'صيدلية الأمل', 14, 5, 3.2),
  ];
  const user = AppUser(
    userId: 'u1',
    name: 'محمد الطيب',
    email: 'mohamed@dawai.app',
    phone: '0991234567',
    userType: UserType.user,
  );

  testWidgets('15 login', (t) => shot(t, '15_login', const LoginScreen()));
  testWidgets(
    '16 register user',
    (t) => shot(t, '16_register_user', const RegisterScreen()),
  );
  testWidgets(
    '17 home',
    (t) => shot(t, '17_user_home', const HomeScreen(user: user)),
  );
  testWidgets(
    '18 home drawer',
    (t) => shot(
      t,
      '18_user_drawer',
      const HomeScreen(user: user),
      before: (t) async {
        final s = t.state<ScaffoldState>(find.byType(Scaffold).first);
        s.hasDrawer ? s.openDrawer() : s.openEndDrawer();
        await t.pumpAndSettle();
      },
    ),
  );
  testWidgets(
    '19 text search',
    (t) => shot(
      t,
      '19_text_search',
      const TextSearchScreen(),
      before: (t) async {
        await t.enterText(find.byType(TextField).first, 'بنادول');
        await t.pump();
      },
    ),
  );
  testWidgets(
    '20 image search',
    (t) => shot(t, '20_image_search', const ImageSearchScreen()),
  );
  final outcome = SearchOutcome(
    sortedByDistance: true,
    results: [
      MedicineSearchResult(
        medicine: const Medicine(
          medicineId: '1',
          tradeName: 'Panadol',
          scientificName: 'Paracetamol',
          pharmaceuticalForm: 'أقراص',
        ),
        offers: offers,
      ),
    ],
  );
  testWidgets(
    '21 results',
    (t) => shot(
      t,
      '21_search_results',
      SearchResultsScreen(outcome: outcome, query: 'بنادول'),
    ),
  );
  testWidgets(
    '22 map',
    (t) => shot(
      t,
      '22_map',
      MapScreen(title: 'Panadol', offers: offers, focus: offers.first),
    ),
  );
  testWidgets(
    '23 pharmacist dashboard approved',
    (t) => shot(
      t,
      '23_pharmacist_dashboard',
      PharmacistDashboard(
        user: _pharmacist,
        pharmaciesSource: Stream.value([approvedPharmacy]),
      ),
    ),
  );
  testWidgets(
    '24 account rejected',
    (t) => shot(
      t,
      '24_pharmacist_account_rejected',
      const AccountStatusScreen(
        user: AppUser(
          userId: 'ph',
          name: 'أحمد محمد علي',
          email: 'ahmed@dawai.app',
          userType: UserType.pharmacist,
          licenseNumber: 'SD-PH-2045',
          accountStatus: ReviewStatus.rejected,
          rejectReason: 'رقم الترخيص غير صحيح',
        ),
      ),
    ),
  );
  testWidgets(
    '25 approved pharmacies',
    (t) => shot(
      t,
      '25_admin_approved_pharmacies',
      PharmacyReviewScreen(
        admin: _admin,
        list: PharmacyList.approved,
        pharmaciesSource: Stream.value(_pharmacies),
        ownersSource: {for (final u in _users) u.userId: u},
      ),
    ),
  );
  testWidgets(
    '26 rejected pharmacies',
    (t) => shot(
      t,
      '26_admin_rejected_pharmacies',
      PharmacyReviewScreen(
        admin: _admin,
        list: PharmacyList.rejected,
        pharmaciesSource: Stream.value(_pharmacies),
        ownersSource: {for (final u in _users) u.userId: u},
      ),
    ),
  );

  // حالات ورسائل إضافية.
  Future<void> Function(WidgetTester) dialog(
    void Function(BuildContext) open,
  ) => (t) async {
    open(t.element(find.byType(Scaffold).first));
    await t.pumpAndSettle();
  };
  PharmacyOffer noLoc(PharmacyOffer o, {String? phone}) =>
      PharmacyOffer(pharmacy: o.pharmacy, availability: o.availability);
  const panadol = Medicine(
    medicineId: '1',
    tradeName: 'Panadol',
    scientificName: 'Paracetamol',
    pharmaceuticalForm: 'أقراص',
  );

  testWidgets('27 splash', (t) async {
    await shot(t, '27_splash', const AppSplash(), settle: false);
  });
  testWidgets(
    '28 ask location',
    (t) => shot(
      t,
      '28_ask_location_permission',
      const TextSearchScreen(),
      before: dialog((c) => askLocationPermission(c)),
    ),
  );
  testWidgets(
    '29 results no location',
    (t) => shot(
      t,
      '29_search_results_location_denied',
      SearchResultsScreen(
        query: 'بنادول',
        outcome: SearchOutcome(
          sortedByDistance: false,
          results: [
            MedicineSearchResult(
              medicine: panadol,
              offers: [for (final o in offers) noLoc(o)],
            ),
          ],
        ),
      ),
    ),
  );
  testWidgets(
    '30 results not available now',
    (t) => shot(
      t,
      '30_search_results_not_available',
      SearchResultsScreen(
        query: 'بنادول',
        outcome: const SearchOutcome(
          sortedByDistance: true,
          results: [MedicineSearchResult(medicine: panadol, offers: [])],
        ),
      ),
    ),
  );
  testWidgets(
    '31 results several medicines',
    (t) => shot(
      t,
      '31_search_results_several_medicines',
      SearchResultsScreen(
        query: 'para',
        outcome: SearchOutcome(
          sortedByDistance: true,
          results: [
            MedicineSearchResult(medicine: panadol, offers: offers),
            const MedicineSearchResult(
              medicine: Medicine(
                medicineId: '2',
                tradeName: 'Adol',
                scientificName: 'Paracetamol',
                pharmaceuticalForm: 'شراب',
              ),
              offers: [],
            ),
          ],
        ),
      ),
    ),
  );
  testWidgets(
    '32 text not found',
    (t) => shot(
      t,
      '32_text_search_not_found',
      TextSearchScreen(searchSource: (_) async => const RawSearch([], [], {})),
      before: (t) async {
        await t.enterText(find.byType(TextField).first, 'دواء غير موجود');
        await t.tap(find.text('بحث'));
        await t.pumpAndSettle();
      },
    ),
  );
  testWidgets(
    '33 map details',
    (t) => shot(
      t,
      '33_map_pharmacy_details',
      MapScreen(title: 'Panadol', offers: offers, focus: offers.first),
      before: (t) async {
        await t.tap(find.text('تفاصيل'));
        await t.pumpAndSettle();
      },
    ),
  );
  testWidgets(
    '34 logout confirm',
    (t) => shot(
      t,
      '34_logout_confirm',
      const HomeScreen(user: user),
      before: dialog((c) => confirmAndSignOut(c)),
    ),
  );
  testWidgets(
    '35 deleted account',
    (t) => shot(t, '35_account_deleted', const DeletedAccountView()),
  );
  testWidgets(
    '36 delete pharmacy confirm',
    (t) => shot(
      t,
      '36_pharmacy_delete_confirm',
      PharmacyInfoScreen(
        owner: _pharmacist,
        pharmacy: _ph('p', 'صيدلية الشفاء', ReviewStatus.approved),
      ),
      before: (t) async {
        await t.drag(find.byType(Scrollable).first, const Offset(0, -900));
        await t.pumpAndSettle();
        await t.tap(find.text('حذف'));
        await t.pumpAndSettle();
      },
    ),
  );
  testWidgets(
    '37 reject reason',
    (t) => shot(
      t,
      '37_admin_reject_reason',
      PharmacyReviewScreen(
        admin: _admin,
        list: PharmacyList.pending,
        pharmaciesSource: Stream.value(_pharmacies),
        ownersSource: {for (final u in _users) u.userId: u},
      ),
      before: dialog((c) => askReason(c, 'رفض «صيدلية الشفاء»')),
    ),
  );
  testWidgets(
    '38 delete account confirm',
    (t) => shot(
      t,
      '38_admin_delete_account_confirm',
      AccountsScreen(
        admin: _admin,
        mode: AccountsMode.manage,
        usersSource: Stream.value(_users),
      ),
      before: (t) async {
        await t.tap(find.text('حذف الحساب').first);
        await t.pumpAndSettle();
      },
    ),
  );
}
