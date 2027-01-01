import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../core/messages.dart';
import '../../core/text_utils.dart';
import '../../models/app_user.dart';
import '../../services/services.dart';
import '../../widgets/common.dart';
import 'pharmacy_review_screen.dart' show askReason, infoRow, reviewButtons;

/// وضع شاشة الحسابات.
enum AccountsMode {
  /// حسابات الصيادلة الجديدة بانتظار الموافقة على رقم الترخيص (مرة واحدة).
  pharmacistRequests('طلبات حسابات الصيادلة'),

  /// إدارة كل الحسابات: البحث والتصفية والحذف.
  manage('إدارة الحسابات');

  const AccountsMode(this.title);
  final String title;
}

enum _Filter {
  all('الكل'),
  users('المستخدمون'),
  pharmacists('الصيادلة');

  const _Filter(this.label);
  final String label;
}

class AccountsScreen extends StatefulWidget {
  const AccountsScreen({
    super.key,
    required this.admin,
    required this.mode,
    this.usersSource,
  });

  final AppUser admin;
  final AccountsMode mode;

  @visibleForTesting
  final Stream<List<AppUser>>? usersSource;

  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  late final Stream<List<AppUser>> _stream =
      widget.usersSource ?? Services.I.users.watchAll();
  final Set<String> _busy = {};
  final _search = TextEditingController();
  String _query = '';
  _Filter _filter = _Filter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<AppUser> _visible(List<AppUser> all) {
    if (widget.mode == AccountsMode.pharmacistRequests) {
      return all
          .where(
            (u) => u.isPharmacist && u.accountStatus == ReviewStatus.pending,
          )
          .toList();
    }
    final q = TextUtils.normalize(_query);
    return all.where((u) {
      if (u.isAdmin) return false;
      if (_filter == _Filter.users && u.isPharmacist) return false;
      if (_filter == _Filter.pharmacists && !u.isPharmacist) return false;
      if (q.isEmpty) return true;
      return [
        u.name,
        u.email,
        u.phone ?? '',
        u.licenseNumber ?? '',
      ].any((t) => TextUtils.normalize(t).contains(q));
    }).toList();
  }

  Future<void> _run(
    AppUser u,
    Future<void> Function() action,
    String done,
  ) async {
    setState(() => _busy.add(u.userId));
    final ok = await runWithRetry(
      context,
      action,
      networkMessage: Msg.operationNetwork,
      errorTitle: 'تعذرت العملية',
    );
    if (!mounted) return;
    setState(() => _busy.remove(u.userId));
    if (ok) showSnack(context, done);
  }

  Future<void> _review(AppUser u, ReviewStatus status) async {
    String? reason;
    if (status == ReviewStatus.rejected) {
      reason = await askReason(context, 'رفض حساب «${u.name}»');
      if (reason == null || !mounted) return;
    } else {
      final ok = await confirmDialog(
        context,
        title: 'قبول حساب «${u.name}»',
        message:
            'رقم الترخيص: ${u.licenseNumber ?? '-'}\n'
            'بعد القبول يستطيع الصيدلي تسجيل صيدلياته (وكل صيدلية تحتاج '
            'موافقتك أيضاً).',
        confirmLabel: 'قبول',
      );
      if (!ok || !mounted) return;
    }
    await _run(
      u,
      () => Services.I.users.reviewAccount(
        uid: u.userId,
        adminId: widget.admin.userId,
        status: status,
        reason: reason,
      ),
      status == ReviewStatus.approved ? Msg.approved : Msg.rejected,
    );
  }

  Future<void> _delete(AppUser u) async {
    final ok = await confirmDialog(
      context,
      title: 'حذف حساب «${u.name}»',
      message:
          Msg.deleteAccountConfirm +
          (u.isPharmacist ? Msg.deleteAccountPharmacistExtra : ''),
      confirmLabel: 'حذف الحساب',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _run(
      u,
      () => Services.I.users.deleteAccount(
        u,
        adminId: widget.admin.userId,
        pharmacies: Services.I.pharmacies,
      ),
      Msg.accountDeletedDone,
    );
  }

  @override
  Widget build(BuildContext context) {
    final manage = widget.mode == AccountsMode.manage;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          TealHeader(title: widget.mode.title),
          if (manage) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                controller: _search,
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(
                  hintText: 'ابحث بالاسم أو البريد أو الهاتف أو رقم الترخيص',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (final f in _Filter.values) ...[
                    ChoiceChip(
                      label: Text(f.label),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ],
          Expanded(
            child: StreamBuilder<List<AppUser>>(
              stream: _stream,
              builder: (context, snap) {
                if (snap.hasError) {
                  return EmptyState(
                    icon: Icons.error_outline,
                    title: 'تعذر تحميل الحسابات',
                    message: snap.error.toString(),
                  );
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final list = _visible(snap.data!);
                if (list.isEmpty) {
                  return EmptyState(
                    icon: Icons.people_outline,
                    title: manage
                        ? 'لا توجد حسابات مطابقة'
                        : 'لا توجد حسابات صيادلة بانتظار الموافقة',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final u = list[i];
                    return _AccountCard(
                      user: u,
                      busy: _busy.contains(u.userId),
                      manage: manage,
                      onApprove: () => _review(u, ReviewStatus.approved),
                      onReject: () => _review(u, ReviewStatus.rejected),
                      onDelete: () => _delete(u),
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

class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.user,
    required this.busy,
    required this.manage,
    required this.onApprove,
    required this.onReject,
    required this.onDelete,
  });

  final AppUser user;
  final bool busy;
  final bool manage;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final u = user;
    final st = u.accountStatus;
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
                Icon(
                  u.isPharmacist
                      ? Icons.medical_information_outlined
                      : Icons.person,
                  color: AppColors.header,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    u.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                ),
                Chip(
                  label: Text(
                    u.isPharmacist
                        ? '${u.userType.label} • ${st.accountLabel}'
                        : u.userType.label,
                    style: TextStyle(
                      color: u.isPharmacist ? st.color : AppColors.navy,
                    ),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const Divider(),
            infoRow(Icons.mail_outline, u.email),
            if (u.phone != null) infoRow(Icons.phone, u.phone!),
            if (u.isPharmacist)
              infoRow(
                Icons.badge_outlined,
                'رقم الترخيص: ${u.licenseNumber ?? 'غير مسجل'}',
              ),
            if (u.createdAt != null)
              infoRow(
                Icons.schedule,
                'تاريخ الإنشاء: ${Fmt.date(u.createdAt)}',
              ),
            if (st == ReviewStatus.rejected && u.rejectReason != null)
              infoRow(Icons.info_outline, 'سبب الرفض: ${u.rejectReason}'),
            const SizedBox(height: 10),
            if (manage)
              busy
                  ? const Center(child: CircularProgressIndicator())
                  : Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.danger,
                          side: const BorderSide(color: AppColors.danger),
                        ),
                        icon: const Icon(Icons.person_remove_outlined),
                        label: const Text('حذف الحساب'),
                        onPressed: onDelete,
                      ),
                    )
            else
              reviewButtons(
                busy: busy,
                approveLabel: 'قبول',
                rejectLabel: 'رفض',
                onApprove: onApprove,
                onReject: onReject,
              ),
          ],
        ),
      ),
    );
  }
}
