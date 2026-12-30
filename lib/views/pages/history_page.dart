import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/history_model.dart';
import '../../services/api_service.dart';
import '../widgets/state_views.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final ApiService _api = ApiService();

  bool _isLoading = true;
  String? _error;
  List<HistoryModel> _histories = [];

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
      final list = await _api.getHistories();
      if (!mounted) return;
      setState(() {
        _histories = list;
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

    if (_isLoading) {
      return const AppLoadingView(message: 'Memuat riwayat saldo...');
    }
    if (_error != null) {
      return AppErrorView(message: _error!, onRetry: _loadData);
    }
    if (_histories.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          children: const [
            SizedBox(height: 80),
            AppEmptyView(
              icon: Icons.history_outlined,
              title: 'Riwayat Masih Kosong',
              description:
                  'Setiap transaksi simpan, ambil, transfer, atau pembelian akan tercatat otomatis beserta perubahan saldonya.',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        itemCount: _histories.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, idx) {
          final h = _histories[idx];
          final isSimpan = h.aksi == 'simpan';
          final tone = isSimpan ? c.income : c.expense;
          final soft = isSimpan ? c.incomeSoft : c.expenseSoft;

          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: soft,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${h.aksi.toUpperCase()} · ${h.lokasi}',
                          style: TextStyle(
                            color: tone,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        AppFormatters.shortDate(h.createdAt),
                        style: TextStyle(color: c.textSecondary, fontSize: 11),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          h.keterangan,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${isSimpan ? '+' : '-'}${AppFormatters.rupiah(h.jumlah)}',
                        style: TextStyle(
                          color: tone,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Divider(color: c.border),
                  const SizedBox(height: 6),
                  Text(
                    'Saldo: ${AppFormatters.rupiah(h.saldoSebelum)}  ->  ${AppFormatters.rupiah(h.saldoSesudah)}',
                    style: TextStyle(
                      color: c.textSecondary,
                      fontSize: 12,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
