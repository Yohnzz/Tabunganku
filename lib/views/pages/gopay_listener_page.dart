import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../services/api_service.dart';
import '../../services/gopay_listener_service.dart';
import '../widgets/state_views.dart';

class GoPayListenerPage extends StatefulWidget {
  const GoPayListenerPage({super.key});

  @override
  State<GoPayListenerPage> createState() => _GoPayListenerPageState();
}

class _GoPayListenerPageState extends State<GoPayListenerPage>
    with WidgetsBindingObserver {
  final GoPayListenerService _listener = GoPayListenerService.instance;
  final ApiService _api = ApiService();

  bool _isLoading = true;
  bool _permissionGranted = false;
  bool _listenerEnabled = true;
  bool _hasChanges = false;
  bool _isSimulating = false;
  int _currentGoPayBalance = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadStatus();
    }
  }

  Future<void> _loadStatus() async {
    setState(() => _isLoading = true);
    final granted = await _listener.isPermissionGranted();
    final enabled = await _listener.isListenerEnabled();
    final synced = await _listener.syncPendingNotifications();
    if (synced > 0) _hasChanges = true;
    int gopaySaldo = 0;
    try {
      final data = await _api.getTabunganData();
      gopaySaldo = data.saldoLokasi['gopay'] ?? 0;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _permissionGranted = granted;
      _listenerEnabled = enabled;
      _currentGoPayBalance = gopaySaldo;
      _isLoading = false;
    });
  }

  Future<void> _openAdjustInitialBalanceDialog() async {
    final ctrl = TextEditingController(
      text: _currentGoPayBalance > 0 ? '$_currentGoPayBalance' : '',
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Atur Saldo Awal GoPay'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Masukkan saldo yang saat ini ada di aplikasi GoPay Anda agar pencatatan otomatis berikutnya akurat.',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.of(ctx).textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Saldo GoPay Saat Ini (Rp)',
                prefixText: 'Rp ',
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
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Simpan Saldo'),
          ),
        ],
      ),
    );

    if (saved != true || !mounted) return;
    final target = int.tryParse(ctrl.text.trim()) ?? -1;
    if (target < 0) return;

    final diff = target - _currentGoPayBalance;
    if (diff == 0) return;

    await _api.ensureStorageExists(
      'GoPay',
      deskripsi: 'Saldo GoPay & pencatatan otomatis',
    );
    final ok = await _api.postTabungan(
      diff > 0 ? 'simpan' : 'ambil',
      'GoPay',
      diff.abs(),
      'Penyesuaian Saldo Awal GoPay',
    );

    if (!mounted) return;
    final c = AppColors.of(context);
    if (ok) {
      _hasChanges = true;
      await _loadStatus();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Saldo GoPay disesuaikan ke ${AppFormatters.rupiah(target)}',
          ),
          backgroundColor: c.income,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Gagal menyesuaikan saldo GoPay'),
          backgroundColor: c.expense,
        ),
      );
    }
  }

  Future<void> _runSimulation({
    required String title,
    required String text,
  }) async {
    setState(() => _isSimulating = true);
    final ok = await _listener.simulateNotification(title: title, text: text);
    if (!mounted) return;
    setState(() {
      _isSimulating = false;
      if (ok) _hasChanges = true;
    });

    final c = AppColors.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Simulasi berhasil dicatat ke lokasi GoPay'
              : 'Simulasi gagal atau dilewati',
        ),
        backgroundColor: ok ? c.income : c.expense,
      ),
    );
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
          title: const Text('Catat Otomatis GoPay'),
          leading: IconButton(
            tooltip: 'Kembali',
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context, _hasChanges),
          ),
        ),
        body: _isLoading
            ? const AppLoadingView(message: 'Memeriksa status izin notifikasi...')
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (!_listener.isSupportedPlatform)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Fitur Notification Listener hanya tersedia di perangkat Android.',
                          style: TextStyle(color: c.textSecondary),
                        ),
                      ),
                    )
                  else ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Izin Akses Notifikasi',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: c.textPrimary,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _permissionGranted
                                        ? c.incomeSoft
                                        : c.accentSoft,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    _permissionGranted ? 'Aktif' : 'Perlu Izin',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: _permissionGranted
                                          ? c.income
                                          : c.accent,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'TabunganKu akan membaca notifikasi mutasi dari aplikasi GoPay / Gojek dan mencatatnya otomatis ke lokasi "GoPay".',
                              style: TextStyle(
                                fontSize: 13,
                                color: c.textSecondary,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: _listener.openPermissionSettings,
                                icon: const Icon(Icons.settings_outlined, size: 18),
                                label: Text(
                                  _permissionGranted
                                      ? 'Kelola Izin di Pengaturan'
                                      : 'Aktifkan Izin Notifikasi',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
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
                                    'Saldo GoPay di TabunganKu',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    AppFormatters.rupiah(_currentGoPayBalance),
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                      color: c.textPrimary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton(
                              onPressed: _openAdjustInitialBalanceDialog,
                              child: const Text('Atur Saldo Awal'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: SwitchListTile(
                        title: Text(
                          'Catat Otomatis Saat Notifikasi Masuk',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: c.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          'Matikan sementara jika tidak ingin mencatat mutasi GoPay otomatis.',
                          style: TextStyle(fontSize: 12, color: c.textSecondary),
                        ),
                        value: _listenerEnabled,
                        onChanged: (val) async {
                          await _listener.setListenerEnabled(val);
                          setState(() => _listenerEnabled = val);
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Uji Parser Notifikasi GoPay',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Gunakan tombol simulasi di bawah untuk menguji pencatatan otomatis ke Supabase tanpa menunggu transfer asli.',
                            style: TextStyle(fontSize: 12, color: c.textSecondary),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _isSimulating
                                      ? null
                                      : () => _runSimulation(
                                            title: 'GoPay',
                                            text:
                                                'Top up saldo Rp 50.000 berhasil masuk ke GoPay',
                                          ),
                                  child: const Text('Tes Uang Masuk'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _isSimulating
                                      ? null
                                      : () => _runSimulation(
                                            title: 'GoPay',
                                            text:
                                                'Pembayaran Rp 25.000 ke Merchant QRIS berhasil',
                                          ),
                                  child: const Text('Tes Uang Keluar'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Log Notifikasi Terdeteksi (${_listener.logs.length})',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_listener.logs.isEmpty)
                    const AppEmptyView(
                      icon: Icons.notifications_none_outlined,
                      title: 'Belum Ada Notifikasi Terdeteksi',
                      description:
                          'Notifikasi GoPay yang terbaca atau hasil simulasi akan muncul di sini.',
                    )
                  else
                    ..._listener.logs.map((log) {
                      final isRecorded = log.status.startsWith('Tercatat');
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            title: Text(
                              log.text.isNotEmpty ? log.text : log.title,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: c.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              '${log.status} · ${AppFormatters.shortDate(log.time)}',
                              style: TextStyle(
                                fontSize: 11,
                                color: isRecorded ? c.income : c.textSecondary,
                              ),
                            ),
                            trailing: log.parsed != null
                                ? Text(
                                    '${log.parsed!.type == 'simpan' ? '+' : '-'}${AppFormatters.rupiah(log.parsed!.amount)}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                      color: log.parsed!.type == 'simpan'
                                          ? c.income
                                          : c.expense,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      );
                    }),
                ],
              ),
      ),
    );
  }
}
