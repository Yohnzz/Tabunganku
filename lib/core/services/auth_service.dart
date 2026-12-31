import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class UserDataSummary {
  final bool hasData;
  final int totalSaldo;

  const UserDataSummary({
    required this.hasData,
    required this.totalSaldo,
  });
}

class CustomProfile {
  final String? customName;
  final String? customAvatarUrl;

  const CustomProfile({
    this.customName,
    this.customAvatarUrl,
  });
}

class AuthService {
  static const String androidRedirectUrl =
      'com.example.tabunganku://login-callback';
  static const MethodChannel _channel =
      MethodChannel('com.example.tabunganku/auth_prefs');

  final SupabaseClient _supabase = Supabase.instance.client;

  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;
  User? get currentUser => _supabase.auth.currentUser;
  bool get isLoggedIn => _supabase.auth.currentSession != null;

  Future<bool> signInWithGoogle() async {
    return _supabase.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: kIsWeb ? null : androidRedirectUrl,
      authScreenLaunchMode: LaunchMode.externalApplication,
    );
  }

  Future<CustomProfile?> fetchCustomProfile() async {
    final uid = currentUser?.id;
    if (uid == null) return null;
    try {
      final row = await _supabase
          .from('profiles')
          .select('custom_name, custom_avatar_url')
          .eq('user_id', uid)
          .maybeSingle();
      if (row == null) return null;
      return CustomProfile(
        customName: row['custom_name'] as String?,
        customAvatarUrl: row['custom_avatar_url'] as String?,
      );
    } catch (_) {
      return null;
    }
  }

  Future<String> uploadAvatarBytes(Uint8List bytes, String ext) async {
    final uid = currentUser!.id;
    final cleanExt = ext.toLowerCase().replaceAll('.', '');
    final fileName =
        '$uid/avatar_${DateTime.now().millisecondsSinceEpoch}.$cleanExt';
    final contentType = cleanExt == 'png' ? 'image/png' : 'image/jpeg';

    await _supabase.storage.from('avatars').uploadBinary(
          fileName,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );

    final publicUrl = _supabase.storage.from('avatars').getPublicUrl(fileName);
    await updateProfile(avatarUrl: publicUrl);
    return publicUrl;
  }

  Future<void> updateProfile({
    String? fullName,
    String? avatarUrl,
  }) async {
    final uid = currentUser?.id;
    if (uid == null) return;

    final existing = await fetchCustomProfile();
    final nextName = fullName ?? existing?.customName;
    final nextAvatar = avatarUrl ?? existing?.customAvatarUrl;

    await _supabase.from('profiles').upsert({
      'user_id': uid,
      'custom_name': nextName,
      'custom_avatar_url': nextAvatar,
      'updated_at': DateTime.now().toIso8601String(),
    });

    final currentData =
        Map<String, dynamic>.from(currentUser?.userMetadata ?? {});
    if (fullName != null) {
      currentData['full_name'] = fullName;
    }
    if (avatarUrl != null) {
      currentData['avatar_url'] = avatarUrl;
    }

    await _supabase.auth.updateUser(
      UserAttributes(data: currentData),
    );
  }

  Future<void> setPendingMigrationUserId(String? userId) async {
    if (kIsWeb || !Platform.isAndroid) return;
    await _channel.invokeMethod('setPendingMigrationUserId', {'userId': userId});
  }

  Future<String?> popPendingMigrationUserId() async {
    if (kIsWeb || !Platform.isAndroid) return null;
    return _channel.invokeMethod<String>('popPendingMigrationUserId');
  }

  Future<UserDataSummary> checkCurrentUserSummary() async {
    final res = await _supabase.rpc('check_current_user_summary');
    if (res is List && res.isNotEmpty) {
      final row = Map<String, dynamic>.from(res.first as Map);
      return UserDataSummary(
        hasData: (row['has_data'] as bool?) ?? false,
        totalSaldo: (row['total_saldo'] as num?)?.toInt() ?? 0,
      );
    }
    return const UserDataSummary(hasData: false, totalSaldo: 0);
  }

  Future<void> migrateUserData(
    String oldUserId, {
    bool overwrite = true,
  }) async {
    await _supabase.rpc(
      'migrate_user_data',
      params: {
        'p_old_user_id': oldUserId,
        'p_overwrite': overwrite,
      },
    );
  }

  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }
}
