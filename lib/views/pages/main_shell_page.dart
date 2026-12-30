import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../pages/auth/login_page.dart';
import '../../providers/auth_provider.dart';
import '../../services/gopay_listener_service.dart';
import '../widgets/theme_toggle_button.dart';
import 'gopay_listener_page.dart';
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

class _MainShellPageState extends State<MainShellPage>
    with WidgetsBindingObserver {
  final GoPayListenerService _goPayListener = GoPayListenerService.instance;
  int _currentIndex = 0;
  int _refreshSeed = 0;
  DateTime? _lastBackPress;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _goPayListener.startListening(onTransactionRecorded: _triggerRefresh);
    _syncGoPayNotifications();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkMigrationNotice());
  }

  Future<void> _checkMigrationNotice() async {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    await auth.completePendingMigrationIfAny();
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

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _goPayListener.stopListening();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncGoPayNotifications();
    }
  }

  Future<void> _syncGoPayNotifications() async {
    final count = await _goPayListener.syncPendingNotifications();
    if (count > 0 && mounted) {
      _triggerRefresh();
    }
  }

  void _triggerRefresh() {
    setState(() => _refreshSeed++);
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

    final pages = [
      TabunganTabPage(key: ValueKey('tabungan_$_refreshSeed'), onDataChanged: _triggerRefresh),
      PembelianTabPage(key: ValueKey('pembelian_$_refreshSeed'), onDataChanged: _triggerRefresh),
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
            const ThemeToggleButton(),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Catat Otomatis GoPay',
              style: IconButton.styleFrom(
                minimumSize: const Size(44, 44),
                backgroundColor: c.surfaceSubtle,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: c.border),
                ),
              ),
              icon: Icon(
                Icons.notifications_active_outlined,
                size: 20,
                color: c.textPrimary,
              ),
              onPressed: () async {
                final updated = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(builder: (_) => const GoPayListenerPage()),
                );
                if (updated == true) _triggerRefresh();
              },
            ),
            const SizedBox(width: 8),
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
              icon: Icon(Icons.account_balance_outlined, size: 20, color: c.textPrimary),
              onPressed: () async {
                final updated = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(builder: (_) => const StorageSettingsPage()),
                );
                if (updated == true) _triggerRefresh();
              },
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
