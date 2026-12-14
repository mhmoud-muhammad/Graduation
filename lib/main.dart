import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app.dart';
import 'core/app_config.dart';
import 'core/app_theme.dart';
import 'firebase_options.dart';
import 'widgets/common.dart';

/// يفتح التطبيق فوراً بشاشة تحميل، ثم يهيّئ Firebase.
/// عند فشل التهيئة أو تأخرها تظهر رسالة واضحة مع إعادة المحاولة
/// بدلاً من البقاء على أيقونة التشغيل.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('DAWAI ERROR: ${details.exceptionAsString()}');
  };
  runZonedGuarded(
    () => runApp(const BootstrapApp()),
    (error, stack) => debugPrint('DAWAI UNCAUGHT: $error\n$stack'),
  );
}

class BootstrapApp extends StatefulWidget {
  const BootstrapApp({super.key});

  @override
  State<BootstrapApp> createState() => _BootstrapAppState();
}

class _BootstrapAppState extends State<BootstrapApp> {
  late Future<void> _init = _initialize();

  Future<void> _initialize() async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      ).timeout(const Duration(seconds: 20));
    }
    // App Check بمزوّد التصحيح حتى يقبل Firebase AI Logic طلبات البحث بالصورة
    // (التطبيق يُثبَّت من خارج متجر Play فلا يصلح Play Integrity).
    // لا يوقف التطبيق إن فشل؛ يتأثر البحث بالصورة فقط.
    try {
      const token = AppConfig.appCheckDebugToken;
      await FirebaseAppCheck.instance.activate(
        providerAndroid: AndroidDebugProvider(
          debugToken: token.isEmpty ? null : token,
        ),
        providerApple: AppleDebugProvider(
          debugToken: token.isEmpty ? null : token,
        ),
      );
    } catch (e) {
      debugPrint('DAWAI APP CHECK ERROR: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _init,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const _LoadingApp();
        }
        if (snap.hasError) {
          final e = snap.error!;
          debugPrint('DAWAI FIREBASE INIT ERROR: $e');
          return SetupRequiredApp(
            error: e is TimeoutException
                ? 'انتهت مهلة الاتصال بـ Firebase، تحقق من الإنترنت ثم أعد المحاولة.'
                : e.toString(),
            onRetry: () => setState(() => _init = _initialize()),
          );
        }
        return const DawaiApp();
      },
    );
  }
}

class _LoadingApp extends StatelessWidget {
  const _LoadingApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BrandMark(),
              SizedBox(height: 30),
              CircularProgressIndicator(color: AppColors.primary),
            ],
          ),
        ),
      ),
    );
  }
}
