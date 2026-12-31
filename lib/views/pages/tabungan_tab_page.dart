import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/penyimpanan_model.dart';
import '../../models/tabungan_model.dart';
import '../../models/template_model.dart';
import '../../services/api_service.dart';
import '../widgets/state_views.dart';

class TabunganTabPage extends StatefulWidget {
  final VoidCallback onDataChanged;

  const TabunganTabPage({super.key, required this.onDataChanged});

  @override
  State<TabunganTabPage> createState() => _TabunganTabPageState();
}

class _TabunganTabPageState extends State<TabunganTabPage> {
  final ApiService _api = ApiService();
  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;
  String? _error;
  TabunganResponse? _data;
  List<PenyimpananModel> _storages = [];
  String _selectedLokasiFilter = 'Semua';
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    HomeWidget.setAppGroupId('group.tabunganku');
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
      final results = await Future.wait([
        _api.getTabunganData(),
        _api.getPenyimpananSettings(),
      ]);
      if (!mounted) return;
      final tabunganData = results[0] as TabunganResponse;
      final storages = results[1] as List<PenyimpananModel>;

      _syncHomeWidget(tabunganData.saldoLokasi);
      setState(() {
        _data = tabunganData;
        _storages = storages;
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

  void _syncHomeWidget(Map<String, int> saldoLokasi) {
    final fmt = NumberFormat.decimalPattern('id');
    HomeWidget.saveWidgetData('dompet', 'Rp ${fmt.format(saldoLokasi['dompet'] ?? 0)}');
    HomeWidget.saveWidgetData('celengan', 'Rp ${fmt.format(saldoLokasi['celengan'] ?? 0)}');
    HomeWidget.saveWidgetData('gopay', 'Rp ${fmt.format(saldoLokasi['gopay'] ?? 0)}');
    HomeWidget.updateWidget(
      name: 'BalanceWidgetProvider',
      androidName: 'BalanceWidgetProvider',
    );
  }

  void _showSnack(String msg, {bool isError = false}) {
    final c = AppColors.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? c.expense : c.income,
      ),
    );
  }

  Future<void> _openTransactionSheet({
    required String initialType,
    Tabungan? existing,
  }) async {
    final storages = _storages.isNotEmpty
        ? _storages
        : [PenyimpananModel(id: 0, namaPenyimpanan: 'Dompet', urutan: 1)];
    final jumlahCtrl = TextEditingController(
      text: existing != null ? AppFormatters.plainNumber(existing.jumlah) : '',
    );
    final ketCtrl = TextEditingController(
      text: existing != null && existing.keterangan != '-' ? existing.keterangan : '',
    );

    String type = existing?.type ?? initialType;
    String lokasi = existing?.lokasi ?? storages.first.namaPenyimpanan;
    if (!storages.any((s) => s.namaPenyimpanan.toLowerCase() == lokasi.toLowerCase())) {
      lokasi = storages.first.namaPenyimpanan;
    }
    bool saveAsTemplate = false;
    bool isSubmitting = false;
    final templatesFuture = _api.getTemplates();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final c = AppColors.of(ctx);
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          existing == null ? 'Catat Transaksi' : 'Ubah Transaksi',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Tutup',
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _TypeChoiceButton(
                            label: 'Simpan',
                            icon: Icons.arrow_downward_rounded,
                            selected: type == 'simpan',
                            activeColor: c.income,
                            onTap: () => setModalState(() => type = 'simpan'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _TypeChoiceButton(
                            label: 'Ambil',
                            icon: Icons.arrow_upward_rounded,
                            selected: type == 'ambil',
                            activeColor: c.expense,
                            onTap: () => setModalState(() => type = 'ambil'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Lokasi Penyimpanan',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: storages.map((s) {
                        final selected =
                            s.namaPenyimpanan.toLowerCase() == lokasi.toLowerCase();
                        return ChoiceChip(
                          label: Text(s.namaPenyimpanan),
                          selected: selected,
                          selectedColor: c.brandSoft,
                          labelStyle: TextStyle(
                            color: selected ? c.brand : c.textPrimary,
                            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                          onSelected: (_) =>
                              setModalState(() => lokasi = s.namaPenyimpanan),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    FutureBuilder<List<TemplateModel>>(
                      future: templatesFuture,
                      builder: (_, snap) {
                        final templates = snap.data ?? [];
                        if (templates.isEmpty || existing != null) {
                          return const SizedBox.shrink();
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Template Cepat',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: c.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: templates.map((t) {
                                return ActionChip(
                                  label: Text(
                                    '${t.keterangan} (${AppFormatters.rupiah(t.nominal)})',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  onPressed: () {
                                    setModalState(() {
                                      jumlahCtrl.text =
                                          AppFormatters.plainNumber(t.nominal);
                                      ketCtrl.text = t.keterangan;
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 12),
                          ],
                        );
                      },
                    ),
                    TextField(
                      controller: jumlahCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        _ThousandsFormatter(),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Nominal (Rp)',
                        hintText: '50.000',
                        prefixText: 'Rp ',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: ketCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Keterangan (Opsional)',
                        hintText: 'Misal: Gaji bulanan, jajan kopi',
                      ),
                    ),
                    if (existing == null) ...[
                      const SizedBox(height: 8),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: saveAsTemplate,
                        onChanged: (v) =>
                            setModalState(() => saveAsTemplate = v ?? false),
                        title: const Text(
                          'Simpan nominal ini sebagai template cepat',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    ElevatedButton(
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              final nominal = int.tryParse(
                                    jumlahCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
                                  ) ??
                                  0;
                              if (nominal <= 0) {
                                _showSnack('Nominal harus lebih dari 0', isError: true);
                                return;
                              }
                              setModalState(() => isSubmitting = true);

                              final ket = ketCtrl.text.trim();
                              bool ok;
                              if (existing == null) {
                                ok = await _api.postTabungan(type, lokasi, nominal, ket);
                                if (ok && saveAsTemplate && ket.isNotEmpty) {
                                  await _api.postNewTemplate(nominal, ket);
                                }
                              } else {
                                ok = await _api.updateTabungan(
                                  existing.id,
                                  type,
                                  lokasi,
                                  nominal,
                                  ket,
                                );
                              }

                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              if (ok) {
                                _showSnack(existing == null
                                    ? 'Transaksi berhasil disimpan'
                                    : 'Transaksi diperbarui');
                                widget.onDataChanged();
                              } else {
                                _showSnack('Gagal menyimpan transaksi', isError: true);
                              }
                            },
                      child: isSubmitting
                          ? SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: c.onBrand,
                              ),
                            )
                          : Text(existing == null ? 'Simpan Transaksi' : 'Simpan Perubahan'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openTransferSheet() async {
    if (_storages.length < 2) {
      _showSnack('Minimal butuh 2 lokasi penyimpanan untuk transfer', isError: true);
      return;
    }
    String from = _storages[0].namaPenyimpanan;
    String to = _storages[1].namaPenyimpanan;
    final nominalCtrl = TextEditingController();
    bool isSubmitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final c = AppColors.of(ctx);
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Transfer Antar Penyimpanan',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: from,
                    decoration: const InputDecoration(labelText: 'Dari Lokasi'),
                    items: _storages
                        .map((s) => DropdownMenuItem(
                              value: s.namaPenyimpanan,
                              child: Text(s.namaPenyimpanan),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModalState(() => from = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: to,
                    decoration: const InputDecoration(labelText: 'Ke Lokasi'),
                    items: _storages
                        .map((s) => DropdownMenuItem(
                              value: s.namaPenyimpanan,
                              child: Text(s.namaPenyimpanan),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModalState(() => to = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nominalCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      _ThousandsFormatter(),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Nominal Transfer (Rp)',
                      prefixText: 'Rp ',
                    ),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            if (from == to) {
                              _showSnack('Lokasi asal dan tujuan harus berbeda',
                                  isError: true);
                              return;
                            }
                            final nominal = int.tryParse(
                                  nominalCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
                                ) ??
                                0;
                            if (nominal <= 0) {
                              _showSnack('Nominal harus lebih dari 0', isError: true);
                              return;
                            }
                            setModalState(() => isSubmitting = true);
                            final ok = await _api.postTransfer(from, to, nominal);
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            if (ok) {
                              _showSnack('Transfer berhasil dicatat');
                              widget.onDataChanged();
                            } else {
                              _showSnack('Gagal memproses transfer', isError: true);
                            }
                          },
                    child: const Text('Proses Transfer'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDelete(Tabungan item) async {
    final c = AppColors.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Transaksi'),
        content: Text(
          'Hapus "${item.keterangan}" sebesar ${AppFormatters.rupiah(item.jumlah)}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: c.expense),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final deleted = await _api.deleteTabungan(item.id);
    if (!mounted) return;
    if (deleted) {
      _showSnack('Transaksi dihapus');
      widget.onDataChanged();
    } else {
      _showSnack('Gagal menghapus transaksi', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);

    if (_isLoading) {
      return const AppLoadingView(message: 'Memuat data tabungan...');
    }
    if (_error != null) {
      return AppErrorView(message: _error!, onRetry: _loadData);
    }

    final data = _data!;
    final now = DateTime.now();
    final todayTransactions = data.transaksi.where((t) {
      final local = t.createdAt.toLocal();
      return local.year == now.year &&
          local.month == now.month &&
          local.day == now.day;
    }).toList();

    final filtered = todayTransactions.where((t) {
      final matchLokasi = _selectedLokasiFilter == 'Semua' ||
          t.lokasi.toLowerCase() == _selectedLokasiFilter.toLowerCase();
      final q = _searchQuery.trim().toLowerCase();
      final matchSearch = q.isEmpty ||
          t.keterangan.toLowerCase().contains(q) ||
          t.lokasi.toLowerCase().contains(q);
      return matchLokasi && matchSearch;
    }).toList();

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          // Primary Balance Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: c.brand,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total Saldo Tabungan',
                  style: TextStyle(
                    color: c.onBrand.withValues(alpha: 0.85),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  AppFormatters.rupiah(data.saldo),
                  style: TextStyle(
                    color: c.onBrand,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _BalanceStat(
                        label: 'Total Simpan',
                        value: AppFormatters.rupiah(data.totalSimpan),
                        color: c.onBrand,
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 30,
                      color: c.onBrand.withValues(alpha: 0.25),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _BalanceStat(
                        label: 'Total Ambil',
                        value: AppFormatters.rupiah(data.totalAmbil),
                        color: c.onBrand,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Primary Action Row
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _openTransactionSheet(initialType: 'simpan'),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Simpan'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _openTransactionSheet(initialType: 'ambil'),
                  icon: Icon(Icons.remove_rounded, size: 18, color: c.expense),
                  label: Text('Ambil', style: TextStyle(color: c.expense)),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _openTransferSheet,
                icon: Icon(Icons.swap_horiz_rounded, size: 18, color: c.accent),
                label: Text('Transfer', style: TextStyle(color: c.accent)),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // Storage Wallets Strip
          Text(
            'Saldo Per Lokasi',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 82,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _storages.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, idx) {
                final s = _storages[idx];
                final nominal =
                    data.saldoLokasi[s.namaPenyimpanan.toLowerCase()] ?? 0;
                final selected = _selectedLokasiFilter.toLowerCase() ==
                    s.namaPenyimpanan.toLowerCase();
                return InkWell(
                  onTap: () => setState(() {
                    _selectedLokasiFilter =
                        selected ? 'Semua' : s.namaPenyimpanan;
                  }),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 146,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: selected ? c.brandSoft : c.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected ? c.brand : c.border,
                        width: selected ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          s.namaPenyimpanan,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: selected ? c.brand : c.textSecondary,
                          ),
                        ),
                        Text(
                          AppFormatters.rupiah(nominal),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 20),
          // Search & Filter
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: 'Cari keterangan atau lokasi...',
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
              ),
              if (_selectedLokasiFilter != 'Semua') ...[
                const SizedBox(width: 8),
                ActionChip(
                  label: Text(_selectedLokasiFilter),
                  avatar: const Icon(Icons.close, size: 16),
                  onPressed: () =>
                      setState(() => _selectedLokasiFilter = 'Semua'),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Transaksi Hari Ini (${filtered.length})',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          if (filtered.isEmpty)
            AppEmptyView(
              icon: Icons.receipt_long_outlined,
              title: todayTransactions.isEmpty
                  ? 'Belum Ada Transaksi Hari Ini'
                  : 'Tidak Ada Hasil',
              description: todayTransactions.isEmpty
                  ? 'Transaksi hari ini akan tampil di sini. Transaksi sebelumnya bisa dilihat di tab Riwayat.'
                  : 'Ubah filter lokasi atau kata kunci pencarian.',
              actionLabel:
                  todayTransactions.isEmpty ? 'Catat Transaksi Hari Ini' : null,
              onAction: todayTransactions.isEmpty
                  ? () => _openTransactionSheet(initialType: 'simpan')
                  : null,
            )
          else
            ...filtered.map((item) {
              final isSimpan = item.type == 'simpan';
              final tone = isSimpan ? c.income : c.expense;
              final soft = isSimpan ? c.incomeSoft : c.expenseSoft;

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: soft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        isSimpan
                            ? Icons.arrow_downward_rounded
                            : Icons.arrow_upward_rounded,
                        color: tone,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      item.keterangan,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      '${item.lokasi} · ${AppFormatters.shortDate(item.createdAt)}',
                      style: TextStyle(color: c.textSecondary, fontSize: 12),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${isSimpan ? '+' : '-'}${AppFormatters.rupiah(item.jumlah)}',
                          style: TextStyle(
                            color: tone,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'Aksi transaksi',
                          onSelected: (action) {
                            if (action == 'edit') {
                              _openTransactionSheet(
                                initialType: item.type,
                                existing: item,
                              );
                            } else if (action == 'delete') {
                              _confirmDelete(item);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('Ubah')),
                            PopupMenuItem(value: 'delete', child: Text('Hapus')),
                          ],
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

class _BalanceStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _BalanceStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: color.withValues(alpha: 0.8),
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _TypeChoiceButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  const _TypeChoiceButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: selected ? activeColor : c.surfaceSubtle,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? activeColor : c.border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? Colors.white : c.textPrimary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : c.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThousandsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue(text: '');
    final number = int.parse(digits);
    final formatted = AppFormatters.plainNumber(number);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
