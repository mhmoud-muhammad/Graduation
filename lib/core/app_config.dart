/// إعدادات عامة للتطبيق.
abstract final class AppConfig {
  static const String appName = 'دوائي';

  /// نموذج Gemini المستخدم لتحليل صور العبوات والروشتات (عبر Firebase AI Logic).
  /// يمكن تغييره بدون تعديل الكود: --dart-define=GEMINI_MODEL=...
  static const String geminiModel = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-3.5-flash-lite',
  );

  /// رمز تصحيح App Check (Debug token) لـ Firebase AI Logic (البحث بالصورة).
  ///
  /// لا يُكتب في الكود (الريبو عام). يُمرَّر وقت البناء من ملف محلي:
  ///   flutter run --dart-define-from-file=dart_defines.json
  /// والملف dart_defines.json (غير مرفوع على الريبو) يحتوي:
  ///   {"APP_CHECK_DEBUG_TOKEN": "<الرمز المسجَّل في Firebase Console>"}
  /// ويُسجَّل نفس الرمز في: App Check ← Apps ← dawai (android) ← ⋮ ←
  /// Manage debug tokens ← Add debug token.
  static const String appCheckDebugToken = String.fromEnvironment(
    'APP_CHECK_DEBUG_TOKEN',
  );

  /// رمز العملة المعروض بجانب الأسعار (جنيه سوداني).
  static const String currency = 'ج.س';

  /// الموقع الافتراضي للخريطة: مدينة عطبرة (عند عدم توفر موقع المستخدم).
  static const double defaultLat = 17.7022;
  static const double defaultLng = 33.9869;

  /// الأشكال الصيدلانية المتاحة عند إضافة دواء (FR-09).
  static const List<String> pharmaceuticalForms = [
    'أقراص',
    'كبسولات',
    'شراب',
    'حقن',
    'مرهم',
    'كريم',
    'قطرات',
    'بخاخ',
    'فوار',
    'تحاميل',
    'أخرى',
  ];

  /// مهلة العمليات الشبكية قبل اعتبار الاتصال ضعيفاً (NFR-06).
  static const Duration networkTimeout = Duration(seconds: 15);
}
