import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();
  StreamSubscription<AuthState>? _authSub;

  bool _isLoading = false;
  bool _isMigrating = false;
  String? _migrationMessage;
  String? _pendingOldUserId;
  int? _targetExistingSaldo;
  bool _awaitingOverwriteConfirmation = false;
  CustomProfile? _customProfile;

  AuthProvider() {
    loadCustomProfile();
    _authSub = _authService.authStateChanges.listen((data) async {
      if (data.event == AuthChangeEvent.signedIn ||
          data.event == AuthChangeEvent.tokenRefreshed ||
          data.event == AuthChangeEvent.userUpdated) {
        await completePendingMigrationIfAny();
        await loadCustomProfile();
      } else if (data.event == AuthChangeEvent.signedOut) {
        _customProfile = null;
        notifyListeners();
      }
    });
  }

  bool get isLoading => _isLoading;
  bool get isMigrating => _isMigrating;
  String? get migrationMessage => _migrationMessage;
  bool get awaitingOverwriteConfirmation => _awaitingOverwriteConfirmation;
  int get targetExistingSaldo => _targetExistingSaldo ?? 0;
  User? get user => _authService.currentUser;
  Stream<AuthState> get authStateChanges => _authService.authStateChanges;

  Future<void> loadCustomProfile() async {
    if (_authService.currentUser == null) {
      _customProfile = null;
      return;
    }
    _customProfile = await _authService.fetchCustomProfile();
    notifyListeners();
  }

  /// Prioritas nama:
  /// 1. Nama kustom di tabel `profiles`
  /// 2. Metadata Google / userMetadata
  /// 3. Email
  String get displayName {
    final saved = _customProfile?.customName?.trim();
    if (saved != null && saved.isNotEmpty) return saved;

    final meta = user?.userMetadata;
    final customName = (meta?['full_name'] as String?)?.trim();
    if (customName != null && customName.isNotEmpty) return customName;
    final name = (meta?['name'] as String?)?.trim();
    if (name != null && name.isNotEmpty) return name;
    return user?.email ?? 'Pengguna TabunganKu';
  }

  /// Prioritas foto profil:
  /// 1. Foto kustom di tabel `profiles` (jika kosong string `""`, berarti sengaja dihapus)
  /// 2. Foto dari Google OAuth metadata
  String? get avatarUrl {
    final saved = _customProfile?.customAvatarUrl;
    if (saved != null) {
      return saved.trim().isEmpty ? null : saved.trim();
    }

    final meta = user?.userMetadata;
    final custom = (meta?['avatar_url'] as String?)?.trim();
    if (custom != null && custom.isNotEmpty) return custom;
    final picture = (meta?['picture'] as String?)?.trim();
    if (picture != null && picture.isNotEmpty) return picture;
    return null;
  }

  Future<String?> loginWithGoogle() async {
    _isLoading = true;
    notifyListeners();
    try {
      final launched = await _authService.signInWithGoogle();
      _isLoading = false;
      notifyListeners();
      if (!launched) {
        return 'Gagal membuka browser untuk login Google.';
      }
      return null;
    } on AuthException catch (e) {
      _isLoading = false;
      notifyListeners();
      return e.message;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      return 'Gagal memulai login Google: $e';
    }
  }

  Future<String?> switchGoogleAccountAndMigrate() async {
    final oldUserId = user?.id;
    if (oldUserId == null) return 'Sesi akun tidak ditemukan.';

    _isLoading = true;
    notifyListeners();
    try {
      await _authService.setPendingMigrationUserId(oldUserId);
      await _authService.signOut();
      final launched = await _authService.signInWithGoogle();
      _isLoading = false;
      notifyListeners();
      if (!launched) {
        await _authService.setPendingMigrationUserId(null);
        return 'Gagal membuka browser untuk memilih akun Google baru.';
      }
      return null;
    } catch (e) {
      await _authService.setPendingMigrationUserId(null);
      _isLoading = false;
      notifyListeners();
      return 'Gagal mengganti akun Google: $e';
    }
  }

  Future<bool> completePendingMigrationIfAny() async {
    final currentId = user?.id;
    if (currentId == null) return false;
    if (_awaitingOverwriteConfirmation) return false;

    final oldUserId = await _authService.popPendingMigrationUserId();
    if (oldUserId == null || oldUserId.isEmpty || oldUserId == currentId) {
      return false;
    }

    _isMigrating = true;
    notifyListeners();
    try {
      final summary = await _authService.checkCurrentUserSummary();
      if (summary.hasData) {
        _pendingOldUserId = oldUserId;
        _targetExistingSaldo = summary.totalSaldo;
        _awaitingOverwriteConfirmation = true;
        _isMigrating = false;
        notifyListeners();
        return false;
      }

      await _authService.migrateUserData(oldUserId, overwrite: true);
      await loadCustomProfile();
      _migrationMessage =
          'Seluruh data dari akun sebelumnya berhasil dipindahkan ke ${user?.email ?? 'akun baru'}.';
      _isMigrating = false;
      notifyListeners();
      return true;
    } catch (e) {
      _migrationMessage = 'Gagal memindahkan data: $e';
      _isMigrating = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> confirmOverwriteMigration() async {
    final oldId = _pendingOldUserId;
    _awaitingOverwriteConfirmation = false;
    _pendingOldUserId = null;
    _targetExistingSaldo = null;

    if (oldId == null || oldId.isEmpty) {
      notifyListeners();
      return false;
    }

    _isMigrating = true;
    notifyListeners();
    try {
      await _authService.migrateUserData(oldId, overwrite: true);
      await loadCustomProfile();
      _migrationMessage =
          'Data akun ini telah diganti dengan seluruh data dari akun sebelumnya.';
      _isMigrating = false;
      notifyListeners();
      return true;
    } catch (e) {
      _migrationMessage = 'Gagal mengganti data akun: $e';
      _isMigrating = false;
      notifyListeners();
      return false;
    }
  }

  void cancelOverwriteMigration() {
    _awaitingOverwriteConfirmation = false;
    _pendingOldUserId = null;
    _targetExistingSaldo = null;
    notifyListeners();
  }

  void clearMigrationMessage() {
    _migrationMessage = null;
  }

  Future<String?> updateProfile({
    String? fullName,
    String? avatarUrl,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      await _authService.updateProfile(
        fullName: fullName,
        avatarUrl: avatarUrl,
      );
      await loadCustomProfile();
      _isLoading = false;
      notifyListeners();
      return null;
    } on AuthException catch (e) {
      _isLoading = false;
      notifyListeners();
      return e.message;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      return 'Gagal memperbarui profil: $e';
    }
  }

  Future<String?> uploadAvatar(Uint8List bytes, String ext) async {
    _isLoading = true;
    notifyListeners();
    try {
      await _authService.uploadAvatarBytes(bytes, ext);
      await loadCustomProfile();
      _isLoading = false;
      notifyListeners();
      return null;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      return 'Gagal mengunggah foto ke Supabase Storage: $e';
    }
  }

  Future<void> logout() async {
    await _authService.setPendingMigrationUserId(null);
    _customProfile = null;
    await _authService.signOut();
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}
