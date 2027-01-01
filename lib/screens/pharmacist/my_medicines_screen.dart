import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../core/text_utils.dart';
import '../../models/availability.dart';
import '../../models/medicine.dart';
import '../../models/pharmacy.dart';
import '../../models/search_models.dart';
import '../../services/services.dart';
import '../../widgets/common.dart';
import 'update_medicine_screen.dart';

/// واجهة أدوية صيدليتي (FR-12): الأدوية المتوفرة في الصيدلية باسمها التجاري
/// والعلمي وأسعارها وكمياتها وأشكالها الصيدلانية.
class MyMedicinesScreen extends StatefulWidget {
  const MyMedicinesScreen({
    super.key,
    required this.pharmacy,
    this.itemsSource,
  });
  final Pharmacy pharmacy;

  /// أدوية جاهزة بديلة عن Firestore (للمعاينة والاختبار فقط).
  @visibleForTesting
  final List<StockItem>? itemsSource;

  @override
  State<MyMedicinesScreen> createState() => _MyMedicinesScreenState();
}

class _MyMedicinesScreenState extends State<MyMedicinesScreen> {
  final Map<String, Medicine> _cache = {};
  final _search = TextEditingController();
  late final Stream<List<StockItem>> _stream =
      (widget.itemsSource != null
              ? Stream.value([
                  for (final i in widget.itemsSource!) i.availability,
                ])
              : Services.I.medicines.watchPharmacyStock(
                  widget.pharmacy.pharmacyId,
                ))
          .asyncMap(_resolve);
  String _query = '';

  @override
  void initState() {
    super.initState();
    for (final i in widget.itemsSource ?? const <StockItem>[]) {
      _cache[i.medicine.medicineId] = i.medicine;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<List<StockItem>> _resolve(List<Availability> stock) async {
    final missing = stock
        .map((a) => a.medicineId)
        .where((id) => !_cache.containsKey(id));
    if (missing.isNotEmpty) {
      _cache.addAll(await Services.I.medicines.getByIds(missing));
    }
    return [
      for (final a in stock)
        if (_cache[a.medicineId] case final m?) StockItem(m, a),
    ]..sort(
      (a, b) => a.medicine.tradeName.toLowerCase().compareTo(
        b.medicine.tradeName.toLowerCase(),
      ),
    );
  }

  /// البحث السريع في أدوية الصيدلية بالاسم التجاري أو العلمي أو الشكل.
  List<StockItem> _filter(List<StockItem> all) {
    final q = TextUtils.normalize(_query);
    if (q.isEmpty) return all;
    return all.where((i) {
      final m = i.medicine;
      return [
        m.tradeName,
        m.scientificName,
        m.pharmaceuticalForm,
      ].any((t) => TextUtils.normalize(t).contains(q));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FBFB),
      body: Column(
        children: [
          TealHeader(
            title: 'أدوية صيدليتي',
            subtitle: widget.pharmacy.pharmacyName,
            backStyle: BackStyle.circle,
            titleSize: 30,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'ابحث في أدوية الصيدلية...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<StockItem>>(
              stream: _stream,
              builder: (context, snap) {
                if (snap.hasError) {
                  return const EmptyState(
                    icon: Icons.wifi_off,
                    title: 'تعذر تحميل الأدوية',
                    message: 'تحقق من الاتصال بالإنترنت ثم أعد فتح الشاشة.',
                  );
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final all = snap.data!;
                if (all.isEmpty) {
                  return const EmptyState(
                    icon: Icons.medication_outlined,
                    title: 'لا توجد أدوية بعد',
                    message: 'أضف الأدوية من "إضافة دواء" في لوحة الصيدلي.',
                  );
                }
                final shown = _filter(all);
                if (shown.isEmpty) {
                  return EmptyState(
                    icon: Icons.search_off,
                    title: 'لا يوجد دواء باسم «$_query» في الصيدلية',
                  );
                }
                final expired = all.where((i) => i.availability.isExpired);
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 30),
                  itemCount: shown.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    if (i == 0) {
                      return Text(
                        '${shown.length} من ${all.length} دواء'
                        '${expired.isEmpty ? '' : ' • ${expired.length} منتهي الصلاحية'}',
                        style: TextStyle(
                          color: expired.isEmpty
                              ? AppColors.muted
                              : AppColors.danger,
                          fontWeight: FontWeight.w700,
                        ),
                      );
                    }
                    final item = shown[i - 1];
                    return _StockCard(
                      item: item,
                      onTap: widget.pharmacy.isApproved
                          ? () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => UpdateMedicineScreen(
                                  pharmacy: widget.pharmacy,
                                  initial: item,
                                ),
                              ),
                            )
                          : null,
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

class _StockCard extends StatelessWidget {
  const _StockCard({required this.item, required this.onTap});
  final StockItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final m = item.medicine;
    final a = item.availability;
    final expired = a.isExpired;
    final soon = a.expiresSoon();
    final textColor = expired ? AppColors.danger : const Color(0xFF1A1F36);
    Widget row(
      IconData icon,
      String label,
      String value, {
      bool big = false,
      Color? color,
    }) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: big ? 22 : 19,
            color: color ?? (expired ? AppColors.danger : AppColors.header),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              '$label: $value',
              style: TextStyle(
                fontSize: big ? 20 : 17,
                fontWeight: big ? FontWeight.w800 : FontWeight.w600,
                color: color ?? textColor,
              ),
            ),
          ),
        ],
      ),
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: expired
          ? const BorderSide(color: AppColors.danger, width: 2)
          : BorderSide.none,
    );
    return Material(
      color: expired ? const Color(0xFFFDECEC) : AppColors.mintCard,
      shape: shape,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Column(
            children: [
              row(
                Icons.payments_outlined,
                'الاسم التجاري',
                m.tradeName,
                big: true,
              ),
              row(Icons.description_outlined, 'الاسم العلمي', m.scientificName),
              row(Icons.inventory_2_outlined, 'السعر', Fmt.price(a.price)),
              row(
                Icons.inventory_2_outlined,
                'الكمية',
                a.quantity == 0 ? '0 (نفدت الكمية)' : '${a.quantity}',
              ),
              row(
                Icons.medication_outlined,
                'الشكل الصيدلاني',
                m.pharmaceuticalForm,
              ),
              row(
                Icons.factory_outlined,
                'تاريخ الإنتاج',
                a.productionDate == null
                    ? 'غير محدد'
                    : Fmt.day(a.productionDate),
              ),
              row(
                Icons.event_busy_outlined,
                'تاريخ الانتهاء',
                a.expiryDate == null
                    ? 'غير محدد'
                    : '${Fmt.day(a.expiryDate)}'
                          '${expired
                              ? ' (منتهي الصلاحية)'
                              : soon
                              ? ' (قارب على الانتهاء)'
                              : ''}',
                big: expired,
                color: expired
                    ? AppColors.danger
                    : soon
                    ? ReviewStatus.pending.color
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
