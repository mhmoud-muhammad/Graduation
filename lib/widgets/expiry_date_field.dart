import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/messages.dart';

/// حقل اختيار تاريخ انتهاء صلاحية الدواء (إلزامي).
class ExpiryDateField extends FormField<DateTime> {
  ExpiryDateField({
    super.key,
    super.initialValue,
    required ValueChanged<DateTime> onChanged,
  }) : super(
         validator: (v) => v == null ? Msg.needExpiry : null,
         builder: (state) {
           final v = state.value;
           final now = DateTime.now();
           final expired =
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
                   final picked = await showDatePicker(
                     context: state.context,
                     initialDate: v ?? now.add(const Duration(days: 365)),
                     firstDate: DateTime(now.year - 5),
                     lastDate: DateTime(now.year + 15),
                     helpText: 'تاريخ انتهاء الصلاحية',
                   );
                   if (picked != null) {
                     state.didChange(picked);
                     onChanged(picked);
                   }
                 },
                 child: InputDecorator(
                   isEmpty: v == null,
                   decoration: InputDecoration(
                     hintText: 'تاريخ انتهاء الصلاحية',
                     errorText: state.errorText,
                     suffixIcon: Icon(
                       Icons.event,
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
                           'تاريخ الصلاحية: ${Fmt.day(v)}',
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
