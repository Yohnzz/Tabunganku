import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../models/penyimpanan_model.dart';
import '../../services/api_service.dart';
import '../widgets/state_views.dart';

class StorageSettingsPage extends StatefulWidget {
  const StorageSettingsPage({super.key});

  @override
  State<StorageSettingsPage> createState() => _StorageSettingsPageState();
}

class _StorageSettingsPageState extends State<StorageSettingsPage> {
  final ApiService _api = ApiService();

  bool _isLoading = true;
  String? _error;
  bool _hasChanges = false;
  List<PenyimpananModel> _storages = [];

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
      final list = await _api.getPenyimpananSettings();
      if (!mounted) return;
      setState(() {
        _storages = list;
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

  Future<void> _openFormDialog({PenyimpananModel? existing}) async {
    final nameCtrl =
        TextEditingController(text: existing?.namaPenyimpanan ?? '');
    final descCtrl = TextEditingController(text: existing?.deskripsi ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Tambah Lokasi' : 'Ubah Lokasi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Nama Lokasi',
                hintText: 'Misal: Bank BCA, GoPay, Dompet',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(
                labelText: 'Deskripsi (Opsional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              final nama = nameCtrl.text.trim();
              if (nama.isEmpty) {
                _showSnack('Nama lokasi wajib diisi', isError: true);
                return;
              }
              final desc = descCtrl.text.trim().isEmpty
                  ? null
                  : descCtrl.text.trim();
              final ok = existing == null
                  ? await _api.addPenyimpanan(nama, desc)
                  : await _api.updatePenyimpanan(existing.id, nama, desc);
              if (!ctx.mounted) return;
              Navigator.pop(ctx, ok);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (saved == true) {
      _hasChanges = true;
      _showSnack(existing == null ? 'Lokasi ditambahkan' : 'Lokasi diperbarui');
      _loadData();
    }
  }

  Future<void> _deleteStorage(PenyimpananModel item) async {
    if (_storages.length <= 1) {
      _showSnack('Minimal harus ada 1 lokasi penyimpanan', isError: true);
      return;
    }
    final ok = await _api.deletePenyimpanan(item.id);
    if (!mounted) return;
    if (ok) {
      _hasChanges = true;
      _showSnack('Lokasi dihapus');
      _loadData();
    } else {
      _showSnack('Gagal menghapus lokasi', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _hasChanges);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Lokasi Penyimpanan'),
          leading: IconButton(
            tooltip: 'Kembali',
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context, _hasChanges),
          ),
          actions: [
            if (_storages.length < 6)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: TextButton.icon(
                  onPressed: () => _openFormDialog(),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Tambah'),
                ),
              ),
          ],
        ),
        body: _isLoading
            ? const AppLoadingView(message: 'Memuat lokasi penyimpanan...')
            : _error != null
                ? AppErrorView(message: _error!, onRetry: _loadData)
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _storages.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final item = _storages[idx];
                      return Card(
                        child: ListTile(
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: c.brandSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.account_balance_wallet_outlined,
                              color: c.brand,
                              size: 20,
                            ),
                          ),
                          title: Text(
                            item.namaPenyimpanan,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                          subtitle: item.deskripsi != null
                              ? Text(
                                  item.deskripsi!,
                                  style: TextStyle(
                                    color: c.textSecondary,
                                    fontSize: 12,
                                  ),
                                )
                              : null,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Ubah lokasi',
                                icon: const Icon(Icons.edit_outlined, size: 20),
                                onPressed: () => _openFormDialog(existing: item),
                              ),
                              IconButton(
                                tooltip: 'Hapus lokasi',
                                icon: Icon(
                                  Icons.delete_outline,
                                  size: 20,
                                  color: c.expense,
                                ),
                                onPressed: () => _deleteStorage(item),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
