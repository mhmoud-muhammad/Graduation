import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../core/launchers.dart';
import '../../core/messages.dart';
import '../../models/app_user.dart';
import '../../models/pharmacy.dart';
import '../../services/services.dart';
import '../../widgets/common.dart';

/// القوائم التي يراجعها المدير في شاشة الصيدليات.
enum PharmacyList {
  pending('طلبات تسجيل الصيدليات', Icons.pending_actions),
  changes('طلبات تعديل وحذف الصيدليات', Icons.edit_note),
  approved('الصيدليات المقبولة', Icons.verified_outlined),
  rejected('الصيدليات المرفوضة', Icons.block);

  const PharmacyList(this.title, this.icon);
  final String title;
  final IconData icon;

  bool includes(Pharmacy p) => switch (this) {
    PharmacyList.pending => p.status == ReviewStatus.pending,
    PharmacyList.changes => p.isApproved && p.hasPendingChange,
    PharmacyList.approved => p.isApproved,
    PharmacyList.rejected => p.status == ReviewStatus.rejected,
  };
}

/// قائمة الصيدليات مع أزرار القبول والرفض.
///
/// - طلبات التسجيل: «قبول» أو «رفض» (مع سبب اختياري يظهر للصيدلي).
/// - طلبات التعديل والحذف: مقارنة البيانات الحالية بالجديدة ثم «موافقة» أو
///   «رفض». لا تتغير الصيدلية ولا تُحذف إلا بعد الموافقة.
/// - المقبولة: «إيقاف» لإخفائها من البحث. المرفوضة: «قبول».
class PharmacyReviewScreen extends StatefulWidget {
  const PharmacyReviewScreen({
    super.key,
    required this.admin,
    required this.list,
    this.pharmaciesSource,
    this.ownersSource,
  });

  final AppUser admin;
  final PharmacyList list;

  @visibleForTesting
  final Stream<List<Pharmacy>>? pharmaciesSource;

  /// أصحاب الصيدليات الجاهزون (للمعاينة والاختبار فقط).
  @visibleForTesting
  final Map<String, AppUser>? ownersSource;

  @override
  State<PharmacyReviewScreen> createState() => _PharmacyReviewScreenState();
}

class _PharmacyReviewScreenState extends State<PharmacyReviewScreen> {
  late final Stream<List<Pharmacy>> _stream =
      widget.pharmaciesSource ?? Services.I.pharmacies.watchAll();

  /// أصحاب الصيدليات (يُجلبون مرة واحدة لكل صيدلي).
  late final Map<String, AppUser?> _owners = {...?widget.ownersSource};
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

  Future<void> _run(
    Pharmacy p,
    Future<void> Function() action,
    String done,
  ) async {
    setState(() => _busy.add(p.pharmacyId));
    final ok = await runWithRetry(
      context,
      action,
      networkMessage: Msg.operationNetwork,
      errorTitle: 'تعذر حفظ القرار',
    );
    if (!mounted) return;
    setState(() => _busy.remove(p.pharmacyId));
    if (ok) showSnack(context, done);
  }

  Future<void> _approve(Pharmacy p) async {
    final change = widget.list == PharmacyList.changes ? p.pendingChange : null;
    final ok = await confirmDialog(
      context,
      title: change == null
          ? 'قبول «${p.pharmacyName}»'
          : 'الموافقة على ${change.type.label}',
      message: change == null
          ? Msg.approveConfirm
          : change.type == ChangeType.delete
          ? 'ستُحذف الصيدلية «${p.pharmacyName}» وكل أدويتها نهائياً.'
          : 'ستُستبدل بيانات الصيدلية الحالية بالبيانات الجديدة.',
      confirmLabel: 'موافقة',
      destructive: change?.type == ChangeType.delete,
    );
    if (!ok || !mounted) return;
    final repo = Services.I.pharmacies;
    final adminId = widget.admin.userId;
    await _run(
      p,
      change == null
          ? () => repo.review(
              pharmacyId: p.pharmacyId,
              adminId: adminId,
              status: ReviewStatus.approved,
            )
          : () => repo.approveChange(p, adminId: adminId),
      Msg.approved,
    );
  }

  Future<void> _reject(Pharmacy p) async {
    final reason = await askReason(context, 'رفض «${p.pharmacyName}»');
    if (reason == null || !mounted) return;
    final repo = Services.I.pharmacies;
    final adminId = widget.admin.userId;
    await _run(
      p,
      widget.list == PharmacyList.changes
          ? () => repo.rejectChange(p, adminId: adminId, reason: reason)
          : () => repo.review(
              pharmacyId: p.pharmacyId,
              adminId: adminId,
              status: ReviewStatus.rejected,
              reason: reason,
            ),
      Msg.rejected,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          TealHeader(title: widget.list.title),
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
                final list = snap.data!.where(widget.list.includes).toList();
                _loadOwners(list);
                if (list.isEmpty) {
                  return EmptyState(
                    icon: widget.list.icon,
                    title: 'لا توجد عناصر في «${widget.list.title}»',
                  );
                }
                final isChanges = widget.list == PharmacyList.changes;
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final p = list[i];
                    return _PharmacyCard(
                      pharmacy: p,
                      owner: _owners[p.ownerId],
                      showChange: isChanges,
                      busy: _busy.contains(p.pharmacyId),
                      approveLabel: isChanges ? 'موافقة' : 'قبول',
                      rejectLabel: widget.list == PharmacyList.approved
                          ? 'إيقاف'
                          : 'رفض',
                      onApprove: widget.list == PharmacyList.approved
                          ? null
                          : () => _approve(p),
                      onReject: widget.list == PharmacyList.rejected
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

/// يطلب من المدير سبب الرفض. يعيد '' إن تُرك فارغاً، أو null عند الإلغاء.
Future<String?> askReason(BuildContext context, String title) {
  final ctrl = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        maxLines: 3,
        decoration: const InputDecoration(
          labelText: 'سبب الرفض (اختياري)',
          hintText: 'مثال: الموقع غير صحيح أو رقم الترخيص غير صالح',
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

/// سطر معلومة بأيقونة (قابل للضغط اختيارياً).
Widget infoRow(
  IconData icon,
  String text, {
  VoidCallback? onTap,
  Color? color,
}) => InkWell(
  onTap: onTap,
  child: Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Icon(icon, size: 20, color: color ?? AppColors.header),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color:
                  color ??
                  (onTap == null ? AppColors.navy : AppColors.directions),
            ),
          ),
        ),
      ],
    ),
  ),
);

/// أزرار القبول والرفض في بطاقات المراجعة.
Widget reviewButtons({
  required bool busy,
  required String approveLabel,
  required String rejectLabel,
  VoidCallback? onApprove,
  VoidCallback? onReject,
}) {
  if (busy) return const Center(child: CircularProgressIndicator());
  return Row(
    children: [
      if (onApprove != null)
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.success,
              minimumSize: const Size(0, 46),
            ),
            icon: const Icon(Icons.check),
            label: Text(approveLabel),
            onPressed: onApprove,
          ),
        ),
      if (onApprove != null && onReject != null) const SizedBox(width: 12),
      if (onReject != null)
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              side: const BorderSide(color: AppColors.danger),
              minimumSize: const Size(0, 46),
            ),
            icon: const Icon(Icons.close),
            label: Text(rejectLabel),
            onPressed: onReject,
          ),
        ),
    ],
  );
}

class _PharmacyCard extends StatelessWidget {
  const _PharmacyCard({
    required this.pharmacy,
    required this.owner,
    required this.showChange,
    required this.busy,
    required this.approveLabel,
    required this.rejectLabel,
    required this.onApprove,
    required this.onReject,
  });

  final Pharmacy pharmacy;
  final AppUser? owner;
  final bool showChange;
  final bool busy;
  final String approveLabel;
  final String rejectLabel;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  @override
  Widget build(BuildContext context) {
    final p = pharmacy;
    final change = showChange ? p.pendingChange : null;
    final st = change != null ? ReviewStatus.pending : p.status;
    final chip = change?.type.label ?? st.label;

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
                  label: Text(chip, style: TextStyle(color: st.color)),
                  backgroundColor: st.color.withValues(alpha: 0.08),
                  side: BorderSide(color: st.color.withValues(alpha: 0.4)),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const Divider(),
            infoRow(
              Icons.person_outline,
              owner == null
                  ? 'صاحب الصيدلية: …'
                  : 'صاحب الصيدلية: ${owner!.name} (${owner!.email})',
            ),
            if (owner?.licenseNumber != null)
              infoRow(
                Icons.badge_outlined,
                'رقم الترخيص: ${owner!.licenseNumber}',
              ),
            if (p.address != null) infoRow(Icons.place_outlined, p.address!),
            if (p.phone != null)
              infoRow(Icons.phone, p.phone!, onTap: () => callPhone(p.phone!)),
            infoRow(
              Icons.map_outlined,
              'الموقع: ${p.latitude.toStringAsFixed(5)}, '
              '${p.longitude.toStringAsFixed(5)} (عرض على الخريطة)',
              onTap: () => openDirections(p.latitude, p.longitude),
            ),
            if (p.createdAt != null && change == null)
              infoRow(Icons.schedule, 'تاريخ الطلب: ${Fmt.date(p.createdAt)}'),
            if (change != null) ...[
              if (change.requestedAt != null)
                infoRow(
                  Icons.schedule,
                  'تاريخ الطلب: ${Fmt.date(change.requestedAt)}',
                ),
              const SizedBox(height: 6),
              if (change.type == ChangeType.delete)
                infoRow(
                  Icons.delete_forever,
                  'يطلب الصيدلي حذف الصيدلية وكل أدويتها',
                  color: AppColors.danger,
                )
              else
                _ChangeTable(current: p, data: change.data ?? const {}),
            ],
            if (p.reviewedAt != null && change == null)
              infoRow(
                Icons.how_to_reg,
                'تاريخ المراجعة: ${Fmt.date(p.reviewedAt)}',
              ),
            if (p.status == ReviewStatus.rejected && p.rejectReason != null)
              infoRow(Icons.info_outline, 'سبب الرفض: ${p.rejectReason}'),
            const SizedBox(height: 10),
            reviewButtons(
              busy: busy,
              approveLabel: approveLabel,
              rejectLabel: rejectLabel,
              onApprove: onApprove,
              onReject: onReject,
            ),
          ],
        ),
      ),
    );
  }
}

/// مقارنة البيانات الحالية بالبيانات الجديدة في طلب التعديل.
class _ChangeTable extends StatelessWidget {
  const _ChangeTable({required this.current, required this.data});
  final Pharmacy current;
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    String coord(Object? lat, Object? lng) =>
        '${(lat as num?)?.toStringAsFixed(5) ?? '-'}, '
        '${(lng as num?)?.toStringAsFixed(5) ?? '-'}';
    final rows = <(String, String, String)>[
      ('الاسم', current.pharmacyName, '${data['pharmacyName'] ?? '-'}'),
      ('العنوان', current.address ?? '-', '${data['address'] ?? '-'}'),
      ('الهاتف', current.phone ?? '-', '${data['phone'] ?? '-'}'),
      (
        'الموقع',
        coord(current.latitude, current.longitude),
        coord(data['latitude'], data['longitude']),
      ),
    ];
    TableRow row(
      List<String> cells, {
      bool header = false,
      bool changed = false,
    }) => TableRow(
      decoration: BoxDecoration(
        color: header
            ? AppColors.iconBox
            : changed
            ? ReviewStatus.pending.color.withValues(alpha: 0.10)
            : null,
      ),
      children: [
        for (final c in cells)
          Padding(
            padding: const EdgeInsets.all(6),
            child: Text(
              c,
              style: TextStyle(
                fontWeight: header || changed
                    ? FontWeight.w800
                    : FontWeight.w500,
                color: AppColors.navy,
              ),
            ),
          ),
      ],
    );
    return Table(
      border: TableBorder.all(color: AppColors.border),
      columnWidths: const {0: IntrinsicColumnWidth()},
      children: [
        row(['الحقل', 'الحالي', 'الجديد'], header: true),
        for (final (label, oldV, newV) in rows)
          row([label, oldV, newV], changed: oldV != newV),
      ],
    );
  }
}
