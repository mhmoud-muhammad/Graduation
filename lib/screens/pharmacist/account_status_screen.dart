import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/messages.dart';
import '../../core/validators.dart';
import '../../models/app_user.dart';
import '../../services/services.dart';
import '../../widgets/common.dart';
import '../auth/logout.dart';

/// تظهر للصيدلي قبل أن يوافق مدير النظام على حسابه (مرة واحدة فقط):
/// - قيد المراجعة: انتظار الموافقة.
/// - مرفوض: سبب الرفض مع إمكانية تصحيح رقم الترخيص وإعادة الإرسال.
class AccountStatusScreen extends StatefulWidget {
  const AccountStatusScreen({super.key, required this.user});
  final AppUser user;

  @override
  State<AccountStatusScreen> createState() => _AccountStatusScreenState();
}

class _AccountStatusScreenState extends State<AccountStatusScreen> {
  final _form = GlobalKey<FormState>();
  late final _license = TextEditingController(text: widget.user.licenseNumber);
  bool _sending = false;

  @override
  void dispose() {
    _license.dispose();
    super.dispose();
  }

  Future<void> _resubmit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _sending = true);
    final ok = await runWithRetry(
      context,
      () => Services.I.users.resubmit(widget.user.userId, _license.text),
      networkMessage: Msg.operationNetwork,
      errorTitle: 'تعذر إرسال الحساب للمراجعة',
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (ok) showSnack(context, Msg.accountResubmitted);
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.user;
    final st = u.accountStatus;
    final rejected = st == ReviewStatus.rejected;
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          TealHeader(
            title: 'حساب الصيدلي',
            subtitle: u.name,
            titleSize: 30,
            alignStart: true,
            showBack: false,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
              children: [
                Icon(st.icon, color: st.color, size: 84),
                const SizedBox(height: 12),
                Text(
                  'حالة الحساب: ${st.accountLabel}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: st.color,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  rejected ? Msg.accountRejected : Msg.accountPending,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 16,
                    height: 1.6,
                  ),
                ),
                if (rejected && u.rejectReason != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    'سبب الرفض: ${u.rejectReason}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                if (rejected)
                  Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _license,
                          decoration: const InputDecoration(
                            labelText: 'رقم ترخيص مزاولة المهنة',
                            prefixIcon: Icon(Icons.badge_outlined),
                          ),
                          validator: (v) =>
                              Validators.required(v, 'رقم الترخيص'),
                        ),
                        const SizedBox(height: 14),
                        LoadingButton(
                          label: 'إعادة الإرسال للمراجعة',
                          loading: _sending,
                          onPressed: _resubmit,
                        ),
                      ],
                    ),
                  )
                else
                  Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.badge_outlined,
                        color: AppColors.header,
                      ),
                      title: const Text('رقم الترخيص'),
                      subtitle: Text(u.licenseNumber ?? '-'),
                    ),
                  ),
                const SizedBox(height: 24),
                Center(
                  child: OutlinedButton.icon(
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
  }
}
