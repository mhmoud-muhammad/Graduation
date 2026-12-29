import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../models/app_user.dart';
import '../../models/pharmacy.dart';
import '../../services/services.dart';
import '../../widgets/common.dart';
import '../../widgets/menu_card.dart';
import '../auth/logout.dart';
import 'pharmacy_review_screen.dart';

/// لوحة تحكم مدير النظام: مراجعة طلبات تسجيل الصيدليات (قبول / رفض)،
/// وعرض الصيدليات المقبولة والمرفوضة، وتسجيل الخروج.
///
/// لا تظهر أي صيدلية للمستخدمين، ولا يستطيع الصيدلي إضافة أدوية إليها،
/// إلا بعد أن يوافق عليها المدير من هذه اللوحة.
class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key, required this.user, this.pharmaciesSource});
  final AppUser user;

  /// مصدر بديل لقائمة الصيدليات (للمعاينة والاختبار فقط).
  @visibleForTesting
  final Stream<List<Pharmacy>>? pharmaciesSource;

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  late final Stream<List<Pharmacy>> _stream =
      widget.pharmaciesSource ?? Services.I.pharmacies.watchAll();

  void _open(PharmacyStatus status) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PharmacyReviewScreen(
          admin: widget.user,
          status: status,
          pharmaciesSource: widget.pharmaciesSource,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Pharmacy>>(
      stream: _stream,
      builder: (context, snap) {
        final list = snap.data ?? const <Pharmacy>[];
        int count(PharmacyStatus s) => list.where((p) => p.status == s).length;
        final pending = count(PharmacyStatus.pending);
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
                  padding: const EdgeInsets.fromLTRB(26, 4, 26, 24),
                  children: [
                    if (snap.hasError)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          'تعذر تحميل الصيدليات: ${snap.error}',
                          style: const TextStyle(color: AppColors.danger),
                        ),
                      ),
                    _StatsRow(
                      total: list.length,
                      pending: pending,
                      approved: count(PharmacyStatus.approved),
                      rejected: count(PharmacyStatus.rejected),
                    ),
                    const SizedBox(height: 18),
                    MenuCard(
                      tinted: true,
                      icon: Icons.pending_actions,
                      title: 'طلبات تسجيل الصيدليات',
                      subtitle: pending == 0
                          ? 'لا توجد طلبات جديدة'
                          : '$pending طلب بانتظار الموافقة',
                      onTap: () => _open(PharmacyStatus.pending),
                    ),
                    const SizedBox(height: 14),
                    MenuCard(
                      tinted: true,
                      icon: Icons.verified_outlined,
                      title: 'الصيدليات المقبولة',
                      onTap: () => _open(PharmacyStatus.approved),
                    ),
                    const SizedBox(height: 14),
                    MenuCard(
                      tinted: true,
                      icon: Icons.block,
                      title: 'الصيدليات المرفوضة',
                      onTap: () => _open(PharmacyStatus.rejected),
                    ),
                    const SizedBox(height: 26),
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
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({
    required this.total,
    required this.pending,
    required this.approved,
    required this.rejected,
  });

  final int total, pending, approved, rejected;

  @override
  Widget build(BuildContext context) {
    Widget tile(String label, int n, Color color) => Expanded(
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
    );
    return Row(
      children: [
        tile('الكل', total, AppColors.navy),
        const SizedBox(width: 8),
        tile('قيد المراجعة', pending, PharmacyStatus.pending.color),
        const SizedBox(width: 8),
        tile('مقبولة', approved, PharmacyStatus.approved.color),
        const SizedBox(width: 8),
        tile('مرفوضة', rejected, PharmacyStatus.rejected.color),
      ],
    );
  }
}
