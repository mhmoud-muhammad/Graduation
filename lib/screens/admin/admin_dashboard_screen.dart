import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../models/app_user.dart';
import '../../models/pharmacy.dart';
import '../../services/services.dart';
import '../../widgets/common.dart';
import '../auth/logout.dart';
import 'accounts_screen.dart';
import 'pharmacy_review_screen.dart';

/// لوحة تحكم مدير النظام:
/// - الموافقة على حسابات الصيادلة الجديدة (مرة واحدة لكل حساب).
/// - الموافقة على تسجيل كل صيدلية جديدة.
/// - الموافقة على طلبات تعديل الصيدليات المقبولة أو حذفها.
/// - عرض الصيدليات المقبولة والمرفوضة.
/// - إدارة الحسابات وحذف حسابات المستخدمين والصيادلة.
class AdminDashboard extends StatefulWidget {
  const AdminDashboard({
    super.key,
    required this.user,
    this.pharmaciesSource,
    this.usersSource,
  });
  final AppUser user;

  /// مصادر بديلة (للمعاينة والاختبار فقط).
  @visibleForTesting
  final Stream<List<Pharmacy>>? pharmaciesSource;
  @visibleForTesting
  final Stream<List<AppUser>>? usersSource;

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  late final Stream<List<Pharmacy>> _pharmacies =
      widget.pharmaciesSource ?? Services.I.pharmacies.watchAll();
  late final Stream<List<AppUser>> _users =
      widget.usersSource ?? Services.I.users.watchAll();

  void _push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  void _openPharmacies(PharmacyList list) => _push(
    PharmacyReviewScreen(
      admin: widget.user,
      list: list,
      pharmaciesSource: widget.pharmaciesSource,
    ),
  );

  void _openAccounts(AccountsMode mode) => _push(
    AccountsScreen(
      admin: widget.user,
      mode: mode,
      usersSource: widget.usersSource,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<AppUser>>(
      stream: _users,
      builder: (context, usersSnap) => StreamBuilder<List<Pharmacy>>(
        stream: _pharmacies,
        builder: (context, snap) {
          final list = snap.data ?? const <Pharmacy>[];
          final users = usersSnap.data ?? const <AppUser>[];
          int count(PharmacyList l) => list.where(l.includes).length;
          final pharmacistRequests = users
              .where(
                (u) =>
                    u.isPharmacist && u.accountStatus == ReviewStatus.pending,
              )
              .length;
          final error = snap.error ?? usersSnap.error;
          return Scaffold(
            backgroundColor: Colors.white,
            body: Column(
              children: [
                TealHeader(
                  title: 'لوحة المدير',
                  subtitle: widget.user.name,
                  titleSize: 32,
                  alignStart: true,
                  showBack: false,
                  curve: 40,
                  endWidget: Container(
                    width: 92,
                    height: 92,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.admin_panel_settings,
                      color: AppColors.header,
                      size: 56,
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
                    children: [
                      if (error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            'تعذر تحميل البيانات: $error',
                            style: const TextStyle(color: AppColors.danger),
                          ),
                        ),
                      _StatsRow(
                        tiles: [
                          (
                            'المستخدمون',
                            users
                                .where((u) => !u.isPharmacist && !u.isAdmin)
                                .length,
                            AppColors.navy,
                          ),
                          (
                            'الصيادلة',
                            users.where((u) => u.isPharmacist).length,
                            AppColors.header,
                          ),
                          (
                            'الصيدليات',
                            count(PharmacyList.approved),
                            ReviewStatus.approved.color,
                          ),
                          (
                            'طلبات',
                            pharmacistRequests +
                                count(PharmacyList.pending) +
                                count(PharmacyList.changes),
                            ReviewStatus.pending.color,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      // كل خيارات المدير في شبكة واحدة تظهر دون تمرير.
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 1.25,
                        children: [
                          _Tile(
                            icon: Icons.how_to_reg,
                            title: 'طلبات حسابات الصيادلة',
                            badge: pharmacistRequests,
                            onTap: () =>
                                _openAccounts(AccountsMode.pharmacistRequests),
                          ),
                          _Tile(
                            icon: PharmacyList.pending.icon,
                            title: PharmacyList.pending.title,
                            badge: count(PharmacyList.pending),
                            onTap: () => _openPharmacies(PharmacyList.pending),
                          ),
                          _Tile(
                            icon: PharmacyList.changes.icon,
                            title: PharmacyList.changes.title,
                            badge: count(PharmacyList.changes),
                            onTap: () => _openPharmacies(PharmacyList.changes),
                          ),
                          _Tile(
                            icon: Icons.manage_accounts,
                            title: 'إدارة الحسابات',
                            onTap: () => _openAccounts(AccountsMode.manage),
                          ),
                          _Tile(
                            icon: PharmacyList.approved.icon,
                            title: PharmacyList.approved.title,
                            onTap: () => _openPharmacies(PharmacyList.approved),
                          ),
                          _Tile(
                            icon: PharmacyList.rejected.icon,
                            title: PharmacyList.rejected.title,
                            onTap: () => _openPharmacies(PharmacyList.rejected),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Center(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(190, 52),
                            side: const BorderSide(
                              color: AppColors.header,
                              width: 2,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            textStyle: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          icon: const Icon(Icons.logout),
                          label: const Text('تسجيل الخروج'),
                          onPressed: () => confirmAndSignOut(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// خيار في شبكة لوحة المدير، مع عدد الطلبات المعلقة إن وُجدت.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(20);
    return Material(
      color: AppColors.dashCard,
      borderRadius: radius,
      elevation: 2,
      shadowColor: AppColors.navy.withValues(alpha: 0.3),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: AppColors.header, size: 40),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            if (badge > 0)
              PositionedDirectional(
                top: 8,
                end: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.danger,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$badge',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.tiles});
  final List<(String, int, Color)> tiles;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (i, (label, n, color)) in tiles.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Text(
                    '$n',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                  FittedBox(
                    child: Text(
                      label,
                      style: const TextStyle(
                        color: AppColors.navy,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
