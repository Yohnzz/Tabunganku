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
  static const int _maxDisplayLimit = 10;

  final ApiService _api = ApiService();
  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;
  String? _error;
  List<HistoryModel> _histories = [];

  String _searchQuery = '';
  int? _selectedDay;
  int? _selectedMonth;
  int? _selectedYear;
  String _quickPreset = 'Semua'; // 'Semua', 'Kemarin', 'Bulan Lalu', 'Tahun Lalu'

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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

  void _applyQuickPreset(String preset) {
    final now = DateTime.now();
    setState(() {
      _quickPreset = preset;
      if (preset == 'Kemarin') {
        final yesterday = now.subtract(const Duration(days: 1));
        _selectedDay = yesterday.day;
        _selectedMonth = yesterday.month;
        _selectedYear = yesterday.year;
      } else if (preset == 'Bulan Lalu') {
        final lastMonth = DateTime(now.year, now.month - 1, 1);
        _selectedDay = null;
        _selectedMonth = lastMonth.month;
        _selectedYear = lastMonth.year;
      } else if (preset == 'Tahun Lalu') {
        _selectedDay = null;
        _selectedMonth = null;
        _selectedYear = now.year - 1;
      } else {
        _selectedDay = null;
        _selectedMonth = null;
        _selectedYear = null;
      }
    });
  }

  void _resetAllFilters() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _selectedDay = null;
      _selectedMonth = null;
      _selectedYear = null;
      _quickPreset = 'Semua';
    });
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

    final currentYear = DateTime.now().year;
    final availableYears = <int>{
      currentYear,
      currentYear - 1,
      ..._histories.map((h) => h.createdAt.toLocal().year),
    }.toList()
      ..sort((a, b) => b.compareTo(a));

    final filtered = _histories.where((h) {
      final local = h.createdAt.toLocal();
      if (_selectedDay != null && local.day != _selectedDay) return false;
      if (_selectedMonth != null && local.month != _selectedMonth) return false;
      if (_selectedYear != null && local.year != _selectedYear) return false;

      final q = _searchQuery.trim().toLowerCase();
      if (q.isNotEmpty) {
        final matchText = h.keterangan.toLowerCase().contains(q) ||
            h.lokasi.toLowerCase().contains(q) ||
            h.aksi.toLowerCase().contains(q);
        if (!matchText) return false;
      }
      return true;
    }).toList();

    final limited = filtered.take(_maxDisplayLimit).toList();
    final hasActiveFilter = _searchQuery.trim().isNotEmpty ||
        _selectedDay != null ||
        _selectedMonth != null ||
        _selectedYear != null;

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'Cari keterangan, lokasi, atau aksi...',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      tooltip: 'Bersihkan pencarian',
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 10),
          // Quick filter buttons
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['Semua', 'Kemarin', 'Bulan Lalu', 'Tahun Lalu']
                  .map((preset) {
                final selected = _quickPreset == preset;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(preset),
                    selected: selected,
                    selectedColor: c.brandSoft,
                    labelStyle: TextStyle(
                      color: selected ? c.brand : c.textPrimary,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                    onSelected: (_) => _applyQuickPreset(preset),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          // Independent Day / Month / Year dropdown filters
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int?>(
                  initialValue: _selectedDay,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Tanggal',
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Semua'),
                    ),
                    ...List.generate(31, (i) {
                      final d = i + 1;
                      return DropdownMenuItem<int?>(
                        value: d,
                        child: Text('$d'),
                      );
                    }),
                  ],
                  onChanged: (v) => setState(() {
                    _selectedDay = v;
                    _quickPreset = 'Custom';
                  }),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<int?>(
                  initialValue: _selectedMonth,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Bulan',
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Semua'),
                    ),
                    ...List.generate(12, (i) {
                      final m = i + 1;
                      return DropdownMenuItem<int?>(
                        value: m,
                        child: Text(AppFormatters.monthName(m)),
                      );
                    }),
                  ],
                  onChanged: (v) => setState(() {
                    _selectedMonth = v;
                    _quickPreset = 'Custom';
                  }),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<int?>(
                  initialValue: _selectedYear,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Tahun',
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Semua'),
                    ),
                    ...availableYears.map(
                      (y) => DropdownMenuItem<int?>(
                        value: y,
                        child: Text('$y'),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() {
                    _selectedYear = v;
                    _quickPreset = 'Custom';
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Counter bar showing total count & 10-item limit
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  hasActiveFilter
                      ? 'Menampilkan ${limited.length} dari ${filtered.length} data hasil filter (maks. $_maxDisplayLimit)'
                      : 'Menampilkan ${limited.length} dari ${filtered.length} total data (maks. $_maxDisplayLimit)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: c.textSecondary,
                  ),
                ),
              ),
              if (hasActiveFilter)
                TextButton(
                  onPressed: _resetAllFilters,
                  child: const Text('Reset'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (limited.isEmpty)
            AppEmptyView(
              icon: Icons.history_outlined,
              title: _histories.isEmpty
                  ? 'Riwayat Masih Kosong'
                  : 'Tidak Ada Riwayat Sesuai Filter',
              description: _histories.isEmpty
                  ? 'Setiap transaksi simpan, ambil, transfer, atau pembelian akan tercatat otomatis beserta perubahan saldonya.'
                  : 'Ubah kata kunci pencarian atau filter tanggal untuk melihat data lain.',
              actionLabel: hasActiveFilter ? 'Reset Filter' : null,
              onAction: hasActiveFilter ? _resetAllFilters : null,
            )
          else
            ...limited.map((h) {
              final isSimpan = h.aksi == 'simpan';
              final tone = isSimpan ? c.income : c.expense;
              final soft = isSimpan ? c.incomeSoft : c.expenseSoft;

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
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
                              style: TextStyle(
                                color: c.textSecondary,
                                fontSize: 11,
                              ),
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
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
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
                ),
              );
            }),
        ],
      ),
    );
  }
}
