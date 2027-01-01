import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/messages.dart';

/// حقلا تاريخ الإنتاج وتاريخ انتهاء الصلاحية (اليوم/الشهر/السنة، إلزاميان).
///
/// التحقق: تاريخ الإنتاج لا يكون في المستقبل، وتاريخ الانتهاء بعد تاريخ
/// الإنتاج. الدواء المنتهي يُسمح بحفظه مع تنبيه بأنه لن يظهر في البحث.
class MedicineDatesField extends StatefulWidget {
  const MedicineDatesField({
    super.key,
    this.initialProduction,
    this.initialExpiry,
    required this.onChanged,
  });

  final DateTime? initialProduction;
  final DateTime? initialExpiry;
  final void Function(DateTime? production, DateTime? expiry) onChanged;

  @override
  State<MedicineDatesField> createState() => _MedicineDatesFieldState();
}

class _MedicineDatesFieldState extends State<MedicineDatesField> {
  late DateTime? _production = widget.initialProduction;
  late DateTime? _expiry = widget.initialExpiry;
  final _expiryKey = GlobalKey<FormFieldState<DateTime>>();

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  String? _validateProduction(DateTime? v) {
    if (v == null) return Msg.needProduction;
    if (_day(v).isAfter(_day(DateTime.now()))) return Msg.productionInFuture;
    return null;
  }

  String? _validateExpiry(DateTime? v) {
    if (v == null) return Msg.needExpiry;
    final p = _production;
    if (p != null && !_day(v).isAfter(_day(p))) {
      return Msg.expiryBeforeProduction;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DateField(
          label: 'تاريخ الإنتاج',
          icon: Icons.factory_outlined,
          initialValue: _production,
          firstDate: DateTime(now.year - 10),
          lastDate: now,
          suggested: _production ?? now,
          validator: _validateProduction,
          onPicked: (d) {
            setState(() => _production = d);
            widget.onChanged(_production, _expiry);
            // إعادة التحقق من تاريخ الانتهاء بعد تغيير تاريخ الإنتاج.
            if (_expiry != null) _expiryKey.currentState?.validate();
          },
        ),
        const SizedBox(height: 16),
        _DateField(
          fieldKey: _expiryKey,
          label: 'تاريخ انتهاء الصلاحية',
          icon: Icons.event_busy_outlined,
          initialValue: _expiry,
          firstDate: _production ?? DateTime(now.year - 10),
          lastDate: DateTime(now.year + 15),
          suggested:
              _expiry ?? (_production ?? now).add(const Duration(days: 730)),
          validator: _validateExpiry,
          warnIfExpired: true,
          onPicked: (d) {
            setState(() => _expiry = d);
            widget.onChanged(_production, _expiry);
          },
        ),
      ],
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    this.fieldKey,
    required this.label,
    required this.icon,
    required this.initialValue,
    required this.firstDate,
    required this.lastDate,
    required this.suggested,
    required this.validator,
    required this.onPicked,
    this.warnIfExpired = false,
  });

  final GlobalKey<FormFieldState<DateTime>>? fieldKey;
  final String label;
  final IconData icon;
  final DateTime? initialValue;
  final DateTime firstDate;
  final DateTime lastDate;
  final DateTime suggested;
  final FormFieldValidator<DateTime> validator;
  final ValueChanged<DateTime> onPicked;
  final bool warnIfExpired;

  @override
  Widget build(BuildContext context) {
    return FormField<DateTime>(
      key: fieldKey,
      initialValue: initialValue,
      validator: validator,
      builder: (state) {
        final v = state.value;
        final now = DateTime.now();
        final expired =
            warnIfExpired &&
            v != null &&
            DateTime(
              v.year,
              v.month,
              v.day,
            ).isBefore(DateTime(now.year, now.month, now.day));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                var initial = v ?? suggested;
                if (initial.isBefore(firstDate)) initial = firstDate;
                if (initial.isAfter(lastDate)) initial = lastDate;
                final picked = await showDatePicker(
                  context: state.context,
                  initialDate: initial,
                  firstDate: firstDate,
                  lastDate: lastDate,
                  helpText: label,
                  initialEntryMode: DatePickerEntryMode.calendar,
                );
                if (picked != null) {
                  state.didChange(picked);
                  onPicked(picked);
                  state.validate();
                }
              },
              child: InputDecorator(
                isEmpty: v == null,
                decoration: InputDecoration(
                  labelText: v == null ? null : label,
                  hintText: '$label (يوم/شهر/سنة)',
                  errorText: state.errorText,
                  errorMaxLines: 2,
                  suffixIcon: Icon(
                    icon,
                    color: expired ? AppColors.danger : null,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 20,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: v == null
                    ? null
                    : Text(
                        Fmt.dayLong(v),
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: expired ? AppColors.danger : null,
                        ),
                      ),
              ),
            ),
            if (expired)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  Msg.expiredWarning,
                  style: TextStyle(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
