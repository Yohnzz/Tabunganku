import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../pages/auth/login_page.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';

class ProfilePage extends StatefulWidget {
  final bool showAppBar;

  const ProfilePage({super.key, this.showAppBar = true});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final ImagePicker _picker = ImagePicker();

  void _showSnack(String msg, {bool isError = false}) {
    final c = AppColors.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? c.expense : c.income,
      ),
    );
  }

  Future<void> _editNameDialog(AuthProvider auth) async {
    final ctrl = TextEditingController(text: auth.displayName);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Nama'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nama Tampilan',
            hintText: 'Masukkan nama Anda',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (saved != true || !mounted) return;
    final newName = ctrl.text.trim();
    if (newName.isEmpty) {
      _showSnack('Nama tidak boleh kosong', isError: true);
      return;
    }

    final err = await auth.updateProfile(fullName: newName);
    if (!mounted) return;
    if (err != null) {
      _showSnack(err, isError: true);
    } else {
      _showSnack('Nama berhasil diperbarui');
    }
  }

  Future<void> _pickAndUploadPhoto(
    AuthProvider auth,
    ImageSource source,
  ) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 800,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;

    final bytes = await picked.readAsBytes();
    final parts = picked.name.split('.');
    final ext = parts.length > 1 ? parts.last : 'jpg';

    final err = await auth.uploadAvatar(bytes, ext);
    if (!mounted) return;
    if (err != null) {
      _showSnack(err, isError: true);
    } else {
      _showSnack('Foto profil berhasil diunggah');
    }
  }

  Future<void> _openPhotoOptions(AuthProvider auth) async {
    final c = AppColors.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Pilih dari Galeri'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadPhoto(auth, ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Ambil Foto Kamera'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadPhoto(auth, ImageSource.camera);
                },
              ),
              if ((auth.avatarUrl ?? '').isNotEmpty)
                ListTile(
                  leading: Icon(Icons.delete_outline, color: c.expense),
                  title: Text(
                    'Hapus Foto Profil',
                    style: TextStyle(color: c.expense),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final err = await auth.updateProfile(avatarUrl: '');
                    if (!mounted) return;
                    if (err != null) {
                      _showSnack(err, isError: true);
                    } else {
                      _showSnack('Foto profil dihapus');
                    }
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmSwitchGoogle(AuthProvider auth) async {
    final c = AppColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ganti Email Google'),
        content: const Text(
          'Anda akan diarahkan ke browser untuk login dengan akun Google baru. '
          'Seluruh data tabungan, riwayat, pembelian, lokasi penyimpanan, dan template '
          'akan dipindahkan ke akun baru, sehingga akun sebelumnya menjadi kosong.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: c.accent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Lanjutkan ke Google'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final err = await auth.switchGoogleAccountAndMigrate();
    if (!mounted) return;
    if (err != null) {
      _showSnack(err, isError: true);
      return;
    }

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (_) => false,
    );
  }

  Future<void> _confirmLogout(AuthProvider auth) async {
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
    await auth.logout();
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
    final themeProvider = context.watch<ThemeProvider>();
    final email = auth.user?.email ?? '-';
    final avatar = auth.avatarUrl;
    final name = auth.displayName;
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'T';

    return Scaffold(
      appBar: widget.showAppBar ? AppBar(title: const Text('Profil Akun')) : null,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 42,
                    backgroundColor: c.brandSoft,
                    backgroundImage:
                        avatar != null ? NetworkImage(avatar) : null,
                    child: avatar == null
                        ? Text(
                            initial,
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: c.brand,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    email,
                    style: TextStyle(fontSize: 13, color: c.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed:
                              auth.isLoading ? null : () => _editNameDialog(auth),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('Edit Nama'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: auth.isLoading
                              ? null
                              : () => _openPhotoOptions(auth),
                          icon: const Icon(Icons.photo_camera_outlined, size: 18),
                          label: const Text('Edit Foto'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: c.brandSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      themeProvider.isDark
                          ? Icons.dark_mode_outlined
                          : Icons.light_mode_outlined,
                      color: c.brand,
                    ),
                  ),
                  title: Text(
                    'Ganti Tema',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    themeProvider.isDark ? 'Mode Gelap Aktif' : 'Mode Terang Aktif',
                    style: TextStyle(fontSize: 12, color: c.textSecondary),
                  ),
                  value: themeProvider.isDark,
                  onChanged: (_) => themeProvider.toggleTheme(),
                ),
                Divider(color: c.border),
                ListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: c.accentSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.swap_horiz_rounded, color: c.accent),
                  ),
                  title: Text(
                    'Ganti Email Google',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    'Pindahkan seluruh data ke akun Google lain',
                    style: TextStyle(fontSize: 12, color: c.textSecondary),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: auth.isLoading ? null : () => _confirmSwitchGoogle(auth),
                ),
                Divider(color: c.border),
                ListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: c.expenseSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.logout_rounded, color: c.expense),
                  ),
                  title: Text(
                    'Keluar Akun',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: c.expense,
                    ),
                  ),
                  subtitle: Text(
                    'Akhiri sesi di perangkat ini',
                    style: TextStyle(fontSize: 12, color: c.textSecondary),
                  ),
                  onTap: auth.isLoading ? null : () => _confirmLogout(auth),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
