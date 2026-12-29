import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../core/launchers.dart';
import '../../core/messages.dart';
import '../../models/app_user.dart';
import '../../models/pharmacy.dart';
import '../../services/services.dart';
import '../../widgets/common.dart';

/// قائمة الصيدليات حسب الحالة ([status]) مع أزرار القبول والرفض.
///
/// - قيد المراجعة: «قبول» أو «رفض» (مع سبب اختياري يظهر للصيدلي).
/// - المقبولة: «إيقاف» (رفض) لإخفائها من نتائج البحث.
/// - المرفوضة: «قبول».
class PharmacyReviewScreen extends StatefulWidget {
  const PharmacyReviewScreen({
    super.key,
    required this.admin,
    required this.status,
    this.pharmaciesSource,
  });

  final AppUser admin;
  final PharmacyStatus status;

  @visibleForTesting
  final Stream<List<Pharmacy>>? pharmaciesSource;

  @override
  State<PharmacyReviewScreen> createState() => _PharmacyReviewScreenState();
}

class _PharmacyReviewScreenState extends State<PharmacyReviewScreen> {
  late final Stream<List<Pharmacy>> _stream =
      widget.pharmaciesSource ?? Services.I.pharmacies.watchAll();

  /// أصحاب الصيدليات (يُجلبون مرة واحدة لكل صيدلي).
  final Map<String, AppUser?> _owners = {};
  final Set<String> _loading = {};
  final Set<String> _busy = {};

  void _loadOwners(List<Pharmacy> list) {
    final missing = list
        .map((p) => p.ownerId)
        .where((id) => id.isNotEmpty)
        .where((id) => !_owners.containsKey(id) && !_loading.contains(id))
        .toSet();
    if (missing.isEmpty || widget.pharmaciesSource != null) return;
    _loading.addAll(missing);
    Services.I.users
        .getByIds(missing)
        .then((found) {
          if (!mounted) return;
          setState(() {
            for (final id in missing) {
              _owners[id] = found[id];
            }
          });
        })
        .catchError((_) {})
        .whenComplete(() => _loading.removeAll(missing));
  }

  String get _title => switch (widget.status) {
    PharmacyStatus.pending => 'طلبات تسجيل الصيدليات',
    PharmacyStatus.approved => 'الصيدليات المقبولة',
    PharmacyStatus.rejected => 'الصيدليات المرفوضة',
  };

  Future<void> _approve(Pharmacy p) async {
    final ok = await confirmDialog(
      context,
      title: 'قبول «${p.pharmacyName}»',
      message: Msg.approveConfirm,
      confirmLabel: 'قبول',
    );
    if (!ok || !mounted) return;
    await _review(p, PharmacyStatus.approved, null, Msg.approved);
  }

  Future<void> _reject(Pharmacy p) async {
    final reason = await _askReason(p);
    if (reason == null || !mounted) return;
    await _review(p, PharmacyStatus.rejected, reason, Msg.rejected);
  }

  Future<void> _review(
    Pharmacy p,
    PharmacyStatus status,
    String? reason,
    String done,
  ) async {
    setState(() => _busy.add(p.pharmacyId));
    final ok = await runWithRetry(
      context,
      () => Services.I.pharmacies.review(
        pharmacyId: p.pharmacyId,
        adminId: widget.admin.userId,
        status: status,
        reason: reason,
      ),
      networkMessage: Msg.operationNetwork,
      errorTitle: 'تعذر حفظ القرار',
    );
    if (!mounted) return;
    setState(() => _busy.remove(p.pharmacyId));
    if (ok) showSnack(context, done);
  }

  /// يعيد سبب الرفض ('' إن تُرك فارغاً) أو null عند الإلغاء.
  Future<String?> _askReason(Pharmacy p) {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('رفض «${p.pharmacyName}»'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'سبب الرفض (اختياري)',
            hintText: 'مثال: الموقع غير صحيح أو بيانات الترخيص ناقصة',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(Msg.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(90, 44),
              backgroundColor: AppColors.danger,
            ),
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('رفض'),
          ),
        ],
      ),
    ).whenComplete(ctrl.dispose);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          TealHeader(title: _title),
          Expanded(
            child: StreamBuilder<List<Pharmacy>>(
              stream: _stream,
              builder: (context, snap) {
                if (snap.hasError) {
                  return EmptyState(
                    icon: Icons.error_outline,
                    title: 'تعذر تحميل الصيدليات',
                    message: snap.error.toString(),
                  );
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final list = snap.data!
                    .where((p) => p.status == widget.status)
                    .toList();
                _loadOwners(list);
                if (list.isEmpty) {
                  return EmptyState(
                    icon: widget.status.icon,
                    title: widget.status == PharmacyStatus.pending
                        ? 'لا توجد طلبات بانتظار الموافقة'
                        : 'لا توجد صيدليات ${widget.status.label}',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final p = list[i];
                    return _PharmacyCard(
                      pharmacy: p,
                      owner: _owners[p.ownerId],
                      busy: _busy.contains(p.pharmacyId),
                      onApprove: p.status == PharmacyStatus.approved
                          ? null
                          : () => _approve(p),
                      onReject: p.status == PharmacyStatus.rejected
                          ? null
                          : () => _reject(p),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PharmacyCard extends StatelessWidget {
  const _PharmacyCard({
    required this.pharmacy,
    required this.owner,
    required this.busy,
    required this.onApprove,
    required this.onReject,
  });

  final Pharmacy pharmacy;
  final AppUser? owner;
  final bool busy;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  @override
  Widget build(BuildContext context) {
    final p = pharmacy;
    final st = p.status;
    Widget row(IconData icon, String text, {VoidCallback? onTap}) => InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.header),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: onTap == null ? AppColors.navy : AppColors.directions,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Card(
      elevation: 2,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.local_pharmacy, color: AppColors.header),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    p.pharmacyName,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                ),
                Chip(
                  avatar: Icon(st.icon, size: 18, color: st.color),
                  label: Text(st.label, style: TextStyle(color: st.color)),
                  backgroundColor: st.color.withValues(alpha: 0.08),
                  side: BorderSide(color: st.color.withValues(alpha: 0.4)),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const Divider(),
            row(
              Icons.person_outline,
              owner == null
                  ? 'صاحب الصيدلية: …'
                  : 'صاحب الصيدلية: ${owner!.name} (${owner!.email})',
            ),
            if (p.address != null) row(Icons.place_outlined, p.address!),
            if (p.phone != null)
              row(Icons.phone, p.phone!, onTap: () => callPhone(p.phone!)),
            row(
              Icons.map_outlined,
              'الموقع: ${p.latitude.toStringAsFixed(5)}, '
              '${p.longitude.toStringAsFixed(5)} (عرض على الخريطة)',
              onTap: () => openDirections(p.latitude, p.longitude),
            ),
            if (p.createdAt != null)
              row(Icons.schedule, 'تاريخ الطلب: ${Fmt.date(p.createdAt)}'),
            if (p.reviewedAt != null)
              row(
                Icons.how_to_reg,
                'تاريخ المراجعة: ${Fmt.date(p.reviewedAt)}',
              ),
            if (st == PharmacyStatus.rejected && p.rejectReason != null)
              row(Icons.info_outline, 'سبب الرفض: ${p.rejectReason}'),
            const SizedBox(height: 10),
            if (busy)
              const Center(child: CircularProgressIndicator())
            else
              Row(
                children: [
                  if (onApprove != null)
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.success,
                          minimumSize: const Size(0, 46),
                        ),
                        icon: const Icon(Icons.check),
                        label: const Text('قبول'),
                        onPressed: onApprove,
                      ),
                    ),
                  if (onApprove != null && onReject != null)
                    const SizedBox(width: 12),
                  if (onReject != null)
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.danger,
                          side: const BorderSide(color: AppColors.danger),
                          minimumSize: const Size(0, 46),
                        ),
                        icon: const Icon(Icons.close),
                        label: Text(
                          st == PharmacyStatus.approved ? 'إيقاف' : 'رفض',
                        ),
                        onPressed: onReject,
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
