import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  static const String androidRedirectUrl =
      'com.example.tabunganku://login-callback';
  static const MethodChannel _channel =
      MethodChannel('com.example.tabunganku/notification_listener');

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

  Future<void> updateProfile({
    String? fullName,
    String? avatarUrl,
  }) async {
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

  Future<void> migrateUserData(String oldUserId) async {
    await _supabase.rpc(
      'migrate_user_data',
      params: {'p_old_user_id': oldUserId},
    );
  }

  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }
}
