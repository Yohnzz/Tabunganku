import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/history_model.dart';
import '../../models/pembelian_model.dart';
import '../../services/api_service.dart';
import '../widgets/cashflow_chart.dart';
import '../widgets/state_views.dart';

class RekapTabPage extends StatefulWidget {
  const RekapTabPage({super.key});

  @override
  State<RekapTabPage> createState() => _RekapTabPageState();
}

class _RekapTabPageState extends State<RekapTabPage> {
  final ApiService _api = ApiService();

  int _selectedMonth = DateTime.now().month;
  int _selectedYear = DateTime.now().year;
  bool _isLoading = true;
  String? _error;

  List<HistoryModel> _monthlyHistories = [];
  List<MonthlyCashflow> _yearlyCashflow = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _api.getMonthlyHistories(_selectedMonth, _selectedYear),
        _api.getYearlyCashflow(_selectedYear),
      ]);
      if (!mounted) return;
      setState(() {
        _monthlyHistories = results[0] as List<HistoryModel>;
        _yearlyCashflow = results[1] as List<MonthlyCashflow>;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final currentYear = DateTime.now().year;
    final years = List.generate(5, (i) => currentYear - 2 + i);

    if (_isLoading) {
      return const AppLoadingView(message: 'Memuat rekap keuangan...');
    }
    if (_error != null) {
      return AppErrorView(message: _error!, onRetry: _loadData);
    }

    final pemasukan = _monthlyHistories
        .where((h) => h.aksi == 'simpan')
        .fold<int>(0, (sum, h) => sum + h.jumlah);
    final pengeluaran = _monthlyHistories
        .where((h) => h.aksi == 'ambil' && !h.keterangan.startsWith('Transfer saldo'))
        .fold<int>(0, (sum, h) => sum + h.jumlah);
    final selisih = pemasukan - pengeluaran;

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Row(
            children: [
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<int>(
                  initialValue: _selectedMonth,
                  decoration: const InputDecoration(labelText: 'Bulan'),
                  items: List.generate(12, (i) {
                    final m = i + 1;
                    return DropdownMenuItem(
                      value: m,
                      child: Text(AppFormatters.monthName(m)),
                    );
                  }),
                  onChanged: (v) {
                    if (v != null) {
                      _selectedMonth = v;
                      _loadData();
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<int>(
                  initialValue: _selectedYear,
                  decoration: const InputDecoration(labelText: 'Tahun'),
                  items: years
                      .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      _selectedYear = v;
                      _loadData();
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _RekapMetricCard(
                  label: 'Pemasukan',
                  value: AppFormatters.rupiah(pemasukan),
                  color: c.income,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _RekapMetricCard(
                  label: 'Pengeluaran',
                  value: AppFormatters.rupiah(pengeluaran),
                  color: c.expense,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _RekapMetricCard(
            label:
                'Selisih (${AppFormatters.monthName(_selectedMonth)} $_selectedYear)',
            value: AppFormatters.rupiah(selisih),
            color: selisih >= 0 ? c.brand : c.expense,
          ),
          const SizedBox(height: 16),
          CashflowChart(data: _yearlyCashflow, year: _selectedYear),
          const SizedBox(height: 18),
          Text(
            'Aktivitas ${AppFormatters.monthName(_selectedMonth)} $_selectedYear (${_monthlyHistories.length})',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          if (_monthlyHistories.isEmpty)
            AppEmptyView(
              icon: Icons.calendar_month_outlined,
              title: 'Belum Ada Aktivitas Bulan Ini',
              description:
                  'Tidak ada catatan transaksi pada ${AppFormatters.monthName(_selectedMonth)} $_selectedYear.',
            )
          else
            ..._monthlyHistories.map((h) {
              final isSimpan = h.aksi == 'simpan';
              final tone = isSimpan ? c.income : c.expense;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    title: Text(
                      h.keterangan,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: c.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      '${h.lokasi} · ${AppFormatters.shortDate(h.createdAt)}',
                      style: TextStyle(fontSize: 12, color: c.textSecondary),
                    ),
                    trailing: Text(
                      '${isSimpan ? '+' : '-'}${AppFormatters.rupiah(h.jumlah)}',
                      style: TextStyle(
                        color: tone,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _RekapMetricCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _RekapMetricCard({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: c.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
