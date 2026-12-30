import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();
  StreamSubscription<AuthState>? _authSub;

  bool _isLoading = false;
  bool _isMigrating = false;
  String? _migrationMessage;

  AuthProvider() {
    _authSub = _authService.authStateChanges.listen((data) async {
      if (data.event == AuthChangeEvent.signedIn ||
          data.event == AuthChangeEvent.tokenRefreshed ||
          data.event == AuthChangeEvent.userUpdated) {
        await completePendingMigrationIfAny();
        notifyListeners();
      } else if (data.event == AuthChangeEvent.signedOut) {
        notifyListeners();
      }
    });
  }

  bool get isLoading => _isLoading;
  bool get isMigrating => _isMigrating;
  String? get migrationMessage => _migrationMessage;
  User? get user => _authService.currentUser;
  Stream<AuthState> get authStateChanges => _authService.authStateChanges;

  String get displayName {
    final meta = user?.userMetadata;
    final customName = (meta?['full_name'] as String?)?.trim();
    if (customName != null && customName.isNotEmpty) return customName;
    final name = (meta?['name'] as String?)?.trim();
    if (name != null && name.isNotEmpty) return name;
    return user?.email ?? 'Pengguna TabunganKu';
  }

  String? get avatarUrl {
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

    final oldUserId = await _authService.popPendingMigrationUserId();
    if (oldUserId == null || oldUserId.isEmpty || oldUserId == currentId) {
      return false;
    }

    _isMigrating = true;
    notifyListeners();
    try {
      await _authService.migrateUserData(oldUserId);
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

  Future<void> logout() async {
    await _authService.setPendingMigrationUserId(null);
    await _authService.signOut();
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}
