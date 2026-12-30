import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/pembelian_model.dart';
import '../../models/penyimpanan_model.dart';
import '../../services/api_service.dart';
import '../widgets/state_views.dart';

class PembelianTabPage extends StatefulWidget {
  final VoidCallback onDataChanged;

  const PembelianTabPage({super.key, required this.onDataChanged});

  @override
  State<PembelianTabPage> createState() => _PembelianTabPageState();
}

class _PembelianTabPageState extends State<PembelianTabPage> {
  final ApiService _api = ApiService();

  bool _isLoading = true;
  String? _error;
  List<PembelianModel> _items = [];
  List<PenyimpananModel> _storages = [];
  int _saldo = 0;
  String _filter = 'Semua';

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
        _api.getPembelianList(),
        _api.getTabunganData(),
        _api.getPenyimpananSettings(),
      ]);
      if (!mounted) return;
      final tabungan = results[1] as dynamic;
      setState(() {
        _items = results[0] as List<PembelianModel>;
        _saldo = tabungan.saldo as int;
        _storages = results[2] as List<PenyimpananModel>;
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

  void _showSnack(String msg, {bool isError = false}) {
    final c = AppColors.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? c.expense : c.income,
      ),
    );
  }

  Future<void> _openAddSheet() async {
    final namaCtrl = TextEditingController();
    final hargaCtrl = TextEditingController();
    int prioritas = 1;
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
                    'Tambah Target Pembelian',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: namaCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama Barang',
                      hintText: 'Misal: SSD 1TB, Sepatu Lari',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: hargaCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Estimasi Harga (Rp)',
                      prefixText: 'Rp ',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: prioritas,
                    decoration: const InputDecoration(labelText: 'Prioritas'),
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('1 - Wajib')),
                      DropdownMenuItem(value: 2, child: Text('2 - Penting')),
                      DropdownMenuItem(value: 3, child: Text('3 - Opsional')),
                    ],
                    onChanged: (v) {
                      if (v != null) setModalState(() => prioritas = v);
                    },
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            final nama = namaCtrl.text.trim();
                            final harga = int.tryParse(hargaCtrl.text) ?? 0;
                            if (nama.isEmpty || harga <= 0) {
                              _showSnack('Nama barang dan harga wajib valid',
                                  isError: true);
                              return;
                            }
                            setModalState(() => isSubmitting = true);
                            final ok = await _api.addPembelian(
                              namaBarang: nama,
                              harga: harga,
                              prioritas: prioritas,
                            );
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            if (ok) {
                              _showSnack('Barang ditambahkan ke daftar');
                              _loadData();
                            } else {
                              _showSnack('Gagal menambah barang', isError: true);
                            }
                          },
                    child: const Text('Simpan ke Daftar Pembelian'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _confirmBeli(PembelianModel item) async {
    if (_saldo < item.harga) {
      _showSnack(
        'Saldo tidak cukup (Saldo: ${AppFormatters.rupiah(_saldo)})',
        isError: true,
      );
      return;
    }

    final storages = _storages.isNotEmpty
        ? _storages
        : [PenyimpananModel(id: 0, namaPenyimpanan: 'Dompet', urutan: 1)];
    String selectedLokasi = storages.first.namaPenyimpanan;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Beli ${item.namaBarang}?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Harga: ${AppFormatters.rupiah(item.harga)}\nSaldo akan otomatis dipotong dan dicatat ke riwayat.',
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: selectedLokasi,
                decoration:
                    const InputDecoration(labelText: 'Ambil Dana dari Lokasi'),
                items: storages
                    .map((s) => DropdownMenuItem(
                          value: s.namaPenyimpanan,
                          child: Text(s.namaPenyimpanan),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDialogState(() => selectedLokasi = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Beli Sekarang'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) return;
    final err = await _api.beliItem(item: item, lokasi: selectedLokasi);
    if (!mounted) return;
    if (err != null) {
      _showSnack(err, isError: true);
    } else {
      _showSnack('${item.namaBarang} berhasil dibeli');
      widget.onDataChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);

    if (_isLoading) {
      return const AppLoadingView(message: 'Memuat daftar pembelian...');
    }
    if (_error != null) {
      return AppErrorView(message: _error!, onRetry: _loadData);
    }

    final wajibCount =
        _items.where((i) => i.prioritas == 1 && !i.dibeli).length;
    final pendingTotal = _items
        .where((i) => !i.dibeli)
        .fold<int>(0, (sum, i) => sum + i.harga);

    final filtered = _items.where((i) {
      if (_filter == 'Belum Dibeli') return !i.dibeli;
      if (_filter == 'Sudah Dibeli') return i.dibeli;
      return true;
    }).toList();

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Target Belum Dibeli',
                          style: TextStyle(color: c.textSecondary, fontSize: 12),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          AppFormatters.rupiah(pendingTotal),
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$wajibCount item prioritas wajib · Saldo tersedia ${AppFormatters.rupiah(_saldo)}',
                          style: TextStyle(color: c.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _openAddSheet,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Tambah'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            children: ['Semua', 'Belum Dibeli', 'Sudah Dibeli'].map((label) {
              final selected = _filter == label;
              return ChoiceChip(
                label: Text(label),
                selected: selected,
                selectedColor: c.brandSoft,
                labelStyle: TextStyle(
                  color: selected ? c.brand : c.textPrimary,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
                onSelected: (_) => setState(() => _filter = label),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          if (filtered.isEmpty)
            AppEmptyView(
              icon: Icons.shopping_bag_outlined,
              title: _items.isEmpty
                  ? 'Daftar Pembelian Kosong'
                  : 'Tidak Ada Barang di Filter Ini',
              description: _items.isEmpty
                  ? 'Tambahkan barang yang ingin Anda beli beserta prioritasnya.'
                  : 'Pilih filter lain untuk melihat daftar pembelian.',
              actionLabel: _items.isEmpty ? 'Tambah Target Pembelian' : null,
              onAction: _items.isEmpty ? _openAddSheet : null,
            )
          else
            ...filtered.map((item) {
              final isWajib = item.prioritas == 1;
              final badgeColor = item.dibeli
                  ? c.income
                  : (isWajib ? c.accent : c.textSecondary);
              final badgeSoft = item.dibeli
                  ? c.incomeSoft
                  : (isWajib ? c.accentSoft : c.surfaceSubtle);

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: badgeSoft,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      item.dibeli
                                          ? 'Sudah Dibeli'
                                          : item.prioritasLabel,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: badgeColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                item.namaBarang,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary,
                                  decoration: item.dibeli
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                AppFormatters.rupiah(item.harga),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: c.brand,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!item.dibeli)
                          ElevatedButton(
                            onPressed: () => _confirmBeli(item),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(72, 44),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 14),
                            ),
                            child: const Text('Beli'),
                          ),
                        IconButton(
                          tooltip: 'Hapus barang',
                          onPressed: () async {
                            final ok = await _api.deletePembelian(item.id);
                            if (ok) _loadData();
                          },
                          icon: Icon(
                            Icons.delete_outline,
                            color: c.textSecondary,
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
