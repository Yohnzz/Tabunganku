import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/pembelian_model.dart';

class CashflowChart extends StatelessWidget {
  final List<MonthlyCashflow> data;
  final int year;

  const CashflowChart({
    super.key,
    required this.data,
    required this.year,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final maxVal = data.fold<int>(
      0,
      (prev, item) => math.max(prev, math.max(item.pemasukan, item.pengeluaran)),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Arus Kas Bulanan ($year)',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                ),
                Row(
                  children: [
                    _LegendItem(color: c.income, label: 'Masuk'),
                    const SizedBox(width: 12),
                    _LegendItem(color: c.expense, label: 'Keluar'),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (maxVal == 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: Text(
                    'Belum ada transaksi pada tahun $year.',
                    style: TextStyle(color: c.textSecondary, fontSize: 13),
                  ),
                ),
              )
            else
              SizedBox(
                height: 170,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: data.map((item) {
                    final inRatio = item.pemasukan / maxVal;
                    final outRatio = item.pengeluaran / maxVal;
                    return Expanded(
                      child: Tooltip(
                        message:
                            '${item.label} $year\nMasuk: ${AppFormatters.rupiah(item.pemasukan)}\nKeluar: ${AppFormatters.rupiah(item.pengeluaran)}',
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    _Bar(
                                      ratio: inRatio,
                                      color: c.income,
                                      trackColor: c.surfaceSubtle,
                                    ),
                                    const SizedBox(width: 2),
                                    _Bar(
                                      ratio: outRatio,
                                      color: c.expense,
                                      trackColor: c.surfaceSubtle,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              item.label,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  final double ratio;
  final Color color;
  final Color trackColor;

  const _Bar({
    required this.ratio,
    required this.color,
    required this.trackColor,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxH = constraints.maxHeight;
        final h = ratio <= 0 ? 3.0 : math.max(6.0, maxH * ratio);
        return Container(
          width: 7,
          height: h,
          decoration: BoxDecoration(
            color: ratio <= 0 ? trackColor : color,
            borderRadius: BorderRadius.circular(3),
          ),
        );
      },
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: c.textSecondary, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
