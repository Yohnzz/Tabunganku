import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'api_service.dart';

class ParsedGoPayNotification {
  final String type; // 'simpan' atau 'ambil'
  final int amount;
  final String keterangan;

  const ParsedGoPayNotification({
    required this.type,
    required this.amount,
    required this.keterangan,
  });
}

class GoPayListenerLog {
  final DateTime time;
  final String title;
  final String text;
  final String status; // 'Tercatat', 'Dilewati', 'Gagal'
  final ParsedGoPayNotification? parsed;

  const GoPayListenerLog({
    required this.time,
    required this.title,
    required this.text,
    required this.status,
    this.parsed,
  });
}

class GoPayListenerService {
  GoPayListenerService._();
  static final GoPayListenerService instance = GoPayListenerService._();

  static const MethodChannel _method =
      MethodChannel('com.example.tabunganku/notification_listener');
  static const EventChannel _events =
      EventChannel('com.example.tabunganku/notification_events');

  final ApiService _api = ApiService();
  final List<GoPayListenerLog> logs = [];
  final Set<String> _recentSignatures = {};
  StreamSubscription<dynamic>? _subscription;

  bool get isSupportedPlatform => !kIsWeb && Platform.isAndroid;

  Future<bool> isPermissionGranted() async {
    if (!isSupportedPlatform) return false;
    try {
      final result = await _method.invokeMethod<bool>('isPermissionGranted');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openPermissionSettings() async {
    if (!isSupportedPlatform) return;
    await _method.invokeMethod('openPermissionSettings');
  }

  Future<bool> isListenerEnabled() async {
    if (!isSupportedPlatform) return false;
    try {
      final result = await _method.invokeMethod<bool>('isListenerEnabled');
      return result ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<void> setListenerEnabled(bool enabled) async {
    if (!isSupportedPlatform) return;
    await _method.invokeMethod('setListenerEnabled', {'enabled': enabled});
  }

  void startListening({required VoidCallback onTransactionRecorded}) {
    if (!isSupportedPlatform) return;
    _subscription?.cancel();
    _subscription = _events.receiveBroadcastStream().listen((event) async {
      if (event is Map) {
        final recorded = await _handleRawPayload(
          Map<String, dynamic>.from(event),
        );
        if (recorded) onTransactionRecorded();
      }
    });
  }

  void stopListening() {
    _subscription?.cancel();
    _subscription = null;
  }

  Future<int> syncPendingNotifications() async {
    if (!isSupportedPlatform) return 0;
    try {
      final enabled = await isListenerEnabled();
      if (!enabled) return 0;

      final rawList =
          await _method.invokeMethod<List<dynamic>>('getPendingNotifications');
      if (rawList == null || rawList.isEmpty) return 0;

      int recordedCount = 0;
      for (final item in rawList) {
        if (item is Map) {
          final ok = await _handleRawPayload(Map<String, dynamic>.from(item));
          if (ok) recordedCount++;
        }
      }
      return recordedCount;
    } catch (_) {
      return 0;
    }
  }

  Future<bool> simulateNotification({
    required String title,
    required String text,
  }) async {
    return _handleRawPayload({
      'packageName': 'com.gojek.gopay',
      'title': title,
      'text': text,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<bool> _handleRawPayload(Map<String, dynamic> payload) async {
    final title = (payload['title'] ?? '').toString().trim();
    final text = (payload['text'] ?? '').toString().trim();
    final ts = (payload['timestamp'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch;

    final parsed = parseGoPayText(title: title, text: text);
    if (parsed == null) {
      _addLog(GoPayListenerLog(
        time: DateTime.fromMillisecondsSinceEpoch(ts),
        title: title,
        text: text,
        status: 'Dilewati (bukan mutasi saldo)',
      ));
      return false;
    }

    // Deduplikasi agar notifikasi update Android tidak tercatat 2 kali
    final bucket = ts ~/ 10000;
    final signature = '${parsed.type}|${parsed.amount}|$title|$bucket';
    if (_recentSignatures.contains(signature)) {
      return false;
    }
    _recentSignatures.add(signature);
    if (_recentSignatures.length > 100) {
      _recentSignatures.remove(_recentSignatures.first);
    }

    await _api.ensureStorageExists(
      'GoPay',
      deskripsi: 'Otomatis dari notifikasi GoPay',
    );

    final ok = await _api.postTabungan(
      parsed.type,
      'GoPay',
      parsed.amount,
      parsed.keterangan,
    );

    _addLog(GoPayListenerLog(
      time: DateTime.fromMillisecondsSinceEpoch(ts),
      title: title,
      text: text,
      status: ok ? 'Tercatat ke GoPay' : 'Gagal menyimpan ke Supabase',
      parsed: parsed,
    ));

    return ok;
  }

  void _addLog(GoPayListenerLog log) {
    logs.insert(0, log);
    if (logs.length > 30) {
      logs.removeLast();
    }
  }

  static ParsedGoPayNotification? parseGoPayText({
    required String title,
    required String text,
  }) {
    final combined = '$title $text'.trim();
    if (combined.isEmpty) return null;

    final amountMatch =
        RegExp(r'Rp\s*([\d.,]+)', caseSensitive: false).firstMatch(combined);
    if (amountMatch == null) return null;

    final digits = amountMatch.group(1)!.replaceAll(RegExp(r'[^0-9]'), '');
    final amount = int.tryParse(digits) ?? 0;
    if (amount <= 0) return null;

    final lower = combined.toLowerCase();

    const incomingKeywords = [
      'masuk',
      'diterima',
      'terima',
      'top up',
      'top-up',
      'topup',
      'cashback',
      'refund',
      'transfer dari',
      'received',
    ];

    const outgoingKeywords = [
      'bayar',
      'pembayaran',
      'dibayar',
      'dikirim',
      'kirim',
      'transfer ke',
      'beli',
      'pembelian',
      'potong',
      'berhasil ke',
      'paid',
      'sent',
    ];

    final isIncoming = incomingKeywords.any(lower.contains);
    final isOutgoing = outgoingKeywords.any(lower.contains);

    if (!isIncoming && !isOutgoing) return null;

    final type = isIncoming && !isOutgoing ? 'simpan' : 'ambil';
    final cleanKet = text.isNotEmpty ? text : title;
    final shortKet =
        cleanKet.length > 80 ? '${cleanKet.substring(0, 77)}...' : cleanKet;

    return ParsedGoPayNotification(
      type: type,
      amount: amount,
      keterangan: 'GoPay: $shortKet',
    );
  }
}
