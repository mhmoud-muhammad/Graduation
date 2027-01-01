import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/messages.dart';
import '../../models/app_user.dart';
import '../../services/services.dart';
import '../../widgets/common.dart';
import '../admin/admin_dashboard_screen.dart';
import '../pharmacist/account_status_screen.dart';
import '../pharmacist/dashboard_screen.dart';
import '../user/home_screen.dart';
import 'login_screen.dart';

/// توجيه المستخدم إلى الواجهة المناسبة حسب حالة الدخول ونوع الحساب (FR-03).
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Services.I;
    return StreamBuilder<User?>(
      stream: s.auth.authStateChanges(),
      builder: (context, authSnap) {
        if (authSnap.connectionState == ConnectionState.waiting) {
          return const AppSplash();
        }
        final user = authSnap.data;
        if (user == null) return const LoginScreen();
        return StreamBuilder<AppUser?>(
          key: ValueKey(user.uid),
          stream: s.users.watch(user.uid),
          builder: (context, snap) {
            if (snap.hasError) {
              return _ProfileError(message: snap.error.toString());
            }
            final profile = snap.data;
            // أثناء إنشاء الحساب قد تصل حالة الدخول قبل حفظ وثيقة المستخدم،
            // أو يكون المدير قد حذف الحساب.
            if (profile == null) return _MissingProfile(uid: user.uid);
            if (profile.isAdmin) return AdminDashboard(user: profile);
            if (profile.isPharmacist) {
              // حساب الصيدلي يحتاج موافقة المدير مرة واحدة.
              return profile.isApproved
                  ? PharmacistDashboard(user: profile)
                  : AccountStatusScreen(user: profile);
            }
            return HomeScreen(user: profile);
          },
        );
      },
    );
  }
}

class _MissingProfile extends StatelessWidget {
  const _MissingProfile({required this.uid});
  final String uid;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: Services.I.users.isDeleted(uid),
      builder: (context, snap) {
        if (snap.data != true) return const AppSplash(showSignOut: true);
        return const DeletedAccountView();
      },
    );
  }
}

/// شاشة «الحساب محذوف» لمن حذف المدير حسابه.
class DeletedAccountView extends StatelessWidget {
  const DeletedAccountView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: EmptyState(
        icon: Icons.person_off_outlined,
        title: 'الحساب محذوف',
        message: Msg.accountDeleted,
        action: OutlinedButton(
          onPressed: () => Services.I.auth.signOut(),
          child: const Text('تسجيل الخروج'),
        ),
      ),
    );
  }
}

/// شاشة البداية أثناء تحميل الحساب.
class AppSplash extends StatelessWidget {
  const AppSplash({super.key, this.showSignOut = false});
  final bool showSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: WaveBackground(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppLogo(size: 130),
              const SizedBox(height: 24),
              const CircularProgressIndicator(color: AppColors.primary),
              if (showSignOut) ...[
                const SizedBox(height: 24),
                TextButton(
                  onPressed: () => Services.I.auth.signOut(),
                  child: const Text('تسجيل الخروج'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileError extends StatelessWidget {
  const _ProfileError({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: EmptyState(
        icon: Icons.error_outline,
        title: 'تعذر تحميل بيانات الحساب',
        message: message,
        action: OutlinedButton(
          onPressed: () => Services.I.auth.signOut(),
          child: const Text('تسجيل الخروج'),
        ),
      ),
    );
  }
}
