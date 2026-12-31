import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../pages/auth/login_page.dart';
import '../../providers/auth_provider.dart';
import 'history_page.dart';
import 'pembelian_tab_page.dart';
import 'profile_page.dart';
import 'rekap_tab_page.dart';
import 'storage_settings_page.dart';
import 'tabungan_tab_page.dart';

class MainShellPage extends StatefulWidget {
  const MainShellPage({super.key});

  @override
  State<MainShellPage> createState() => _MainShellPageState();
}

class _MainShellPageState extends State<MainShellPage> {
  int _currentIndex = 0;
  int _refreshSeed = 0;
  DateTime? _lastBackPress;
  bool _overwriteDialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkMigrationState());
  }

  void _triggerRefresh() {
    setState(() => _refreshSeed++);
  }

  Future<void> _checkMigrationState() async {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    await auth.completePendingMigrationIfAny();
    if (!mounted) return;

    if (auth.awaitingOverwriteConfirmation && !_overwriteDialogOpen) {
      await _showOverwriteDialog(auth);
      return;
    }

    final msg = auth.migrationMessage;
    if (msg != null && mounted) {
      auth.clearMigrationMessage();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: AppColors.of(context).income,
        ),
      );
      _triggerRefresh();
    }
  }

  Future<void> _showOverwriteDialog(AuthProvider auth) async {
    _overwriteDialogOpen = true;
    final saldoText = AppFormatters.rupiah(auth.targetExistingSaldo);

    final confirm = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Akun Sudah Memiliki Data'),
        content: Text(
          'Akun ini sudah memiliki data uang sebanyak $saldoText. '
          'Apakah Anda melanjutkan untuk tetap login di akun ini dan menghapus semua data '
          'yang ada di akun ini untuk diganti dengan data dari akun lama Anda?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Tidak, Batal Pindah'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.of(ctx).expense,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Ganti Data Akun'),
          ),
        ],
      ),
    );

    _overwriteDialogOpen = false;
    if (!mounted) return;

    if (confirm == true) {
      await auth.confirmOverwriteMigration();
      if (!mounted) return;
      final msg = auth.migrationMessage;
      if (msg != null) {
        auth.clearMigrationMessage();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: AppColors.of(context).income,
          ),
        );
      }
      _triggerRefresh();
    } else {
      auth.cancelOverwriteMigration();
    }
  }

  Future<void> _confirmLogout() async {
    final c = AppColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Akun'),
        content: const Text('Anda yakin ingin keluar dari TabunganKu?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: c.expense),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await context.read<AuthProvider>().logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final auth = context.watch<AuthProvider>();
    final userName = auth.displayName;

    if (auth.awaitingOverwriteConfirmation && !_overwriteDialogOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_overwriteDialogOpen) {
          _showOverwriteDialog(auth);
        }
      });
    }

    final pages = [
      TabunganTabPage(
        key: ValueKey('tabungan_$_refreshSeed'),
        onDataChanged: _triggerRefresh,
      ),
      PembelianTabPage(
        key: ValueKey('pembelian_$_refreshSeed'),
        onDataChanged: _triggerRefresh,
      ),
      RekapTabPage(key: ValueKey('rekap_$_refreshSeed')),
      HistoryPage(key: ValueKey('history_$_refreshSeed')),
      const ProfilePage(showAppBar: false),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final now = DateTime.now();
        if (_lastBackPress == null ||
            now.difference(_lastBackPress!) > const Duration(seconds: 2)) {
          _lastBackPress = now;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Tekan sekali lagi untuk keluar aplikasi'),
              duration: Duration(seconds: 2),
            ),
          );
          return;
        }
        SystemNavigator.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('TabunganKu'),
              Text(
                userName,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: c.textSecondary,
                ),
              ),
            ],
          ),
          actions: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  tooltip: 'Kelola Lokasi Penyimpanan',
                  style: IconButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    backgroundColor: c.surfaceSubtle,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: c.border),
                    ),
                  ),
                  icon: Icon(
                    Icons.account_balance_outlined,
                    size: 20,
                    color: c.textPrimary,
                  ),
                  onPressed: () async {
                    final updated = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const StorageSettingsPage(),
                      ),
                    );
                    if (updated == true) _triggerRefresh();
                  },
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: IgnorePointer(
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444),
                        shape: BoxShape.circle,
                        border: Border.all(color: c.surface, width: 1.5),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Keluar Akun',
              style: IconButton.styleFrom(
                minimumSize: const Size(44, 44),
                backgroundColor: c.surfaceSubtle,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: c.border),
                ),
              ),
              icon: Icon(Icons.logout_rounded, size: 20, color: c.expense),
              onPressed: _confirmLogout,
            ),
            const SizedBox(width: 12),
          ],
        ),
        body: IndexedStack(
          index: _currentIndex,
          children: pages,
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: c.border)),
          ),
          child: NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.wallet_outlined),
                selectedIcon: Icon(Icons.wallet),
                label: 'Tabungan',
              ),
              NavigationDestination(
                icon: Icon(Icons.shopping_bag_outlined),
                selectedIcon: Icon(Icons.shopping_bag),
                label: 'Pembelian',
              ),
              NavigationDestination(
                icon: Icon(Icons.bar_chart_outlined),
                selectedIcon: Icon(Icons.bar_chart),
                label: 'Rekap',
              ),
              NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long),
                label: 'Riwayat',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Profil',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
