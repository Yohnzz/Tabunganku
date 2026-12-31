import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/history_model.dart';
import '../models/pembelian_model.dart';
import '../models/penyimpanan_model.dart';
import '../models/tabungan_model.dart';
import '../models/template_model.dart';

class ApiService {
  final SupabaseClient _supabase = Supabase.instance.client;

  String get _userId => _supabase.auth.currentUser!.id;
  static Future<List<PenyimpananModel>>? _penyimpananInFlight;

  // --- KETERANGAN PENYIMPANAN ---

  Future<List<PenyimpananModel>> getPenyimpananSettings() async {
    if (_penyimpananInFlight != null) {
      return _penyimpananInFlight!;
    }
    _penyimpananInFlight = _fetchOrInitPenyimpanan();
    try {
      return await _penyimpananInFlight!;
    } finally {
      _penyimpananInFlight = null;
    }
  }

  Future<List<PenyimpananModel>> _fetchOrInitPenyimpanan() async {
    final response = await _supabase
        .from('keterangan_penyimpanan')
        .select()
        .order('urutan', ascending: true);

    final data = (response as List)
        .map((e) => PenyimpananModel.fromJson(e as Map<String, dynamic>))
        .toList();

    if (data.isEmpty) {
      await _initializeDefaultPenyimpanan();
      final retry = await _supabase
          .from('keterangan_penyimpanan')
          .select()
          .order('urutan', ascending: true);
      return (retry as List)
          .map((e) => PenyimpananModel.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    return data;
  }

  Future<void> _initializeDefaultPenyimpanan() async {
    final check = await _supabase
        .from('keterangan_penyimpanan')
        .select('id')
        .limit(1);
    if ((check as List).isNotEmpty) return;

    await _supabase.from('keterangan_penyimpanan').insert({
      'user_id': _userId,
      'nama_penyimpanan': 'Dompet',
      'urutan': 1,
    });
  }

  Future<void> ensureStorageExists(String nama, {String? deskripsi}) async {
    try {
      final existing = await _supabase
          .from('keterangan_penyimpanan')
          .select('id, nama_penyimpanan');
      final list = existing as List;
      final alreadyExists = list.any((item) =>
          (item['nama_penyimpanan'] as String? ?? '').toLowerCase() ==
          nama.toLowerCase());
      if (alreadyExists) return;

      await _supabase.from('keterangan_penyimpanan').insert({
        'user_id': _userId,
        'nama_penyimpanan': nama,
        'deskripsi': deskripsi,
        'urutan': list.length + 1,
      });
    } catch (_) {
      // Abaikan jika gagal agar pencatatan transaksi tetap berjalan
    }
  }

  Future<bool> addPenyimpanan(String nama, String? deskripsi) async {
    try {
      final existing = await _supabase.from('keterangan_penyimpanan').select('id');
      if ((existing as List).length >= 6) return false;

      await _supabase.from('keterangan_penyimpanan').insert({
        'user_id': _userId,
        'nama_penyimpanan': nama,
        'deskripsi': deskripsi,
        'urutan': existing.length + 1,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> updatePenyimpanan(int id, String nama, String? deskripsi) async {
    try {
      await _supabase.from('keterangan_penyimpanan').update({
        'nama_penyimpanan': nama,
        'deskripsi': deskripsi,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', id);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deletePenyimpanan(int id) async {
    try {
      await _supabase.from('keterangan_penyimpanan').delete().eq('id', id);
      return true;
    } catch (_) {
      return false;
    }
  }

  // --- TABUNGAN & TRANSAKSI ---

  Future<TabunganResponse> getTabunganData() async {
    final response = await _supabase
        .from('tabungans')
        .select()
        .order('created_at', ascending: false);

    final List<Tabungan> transaksi = (response as List)
        .map((item) => Tabungan.fromJson(item as Map<String, dynamic>))
        .toList();

    int totalSimpan = 0;
    int totalAmbil = 0;
    final Map<String, int> saldoLokasi = {};

    for (final t in transaksi) {
      final key = t.lokasi.toLowerCase();
      if (t.type == 'simpan') {
        totalSimpan += t.jumlah;
        saldoLokasi[key] = (saldoLokasi[key] ?? 0) + t.jumlah;
      } else {
        totalAmbil += t.jumlah;
        saldoLokasi[key] = (saldoLokasi[key] ?? 0) - t.jumlah;
      }
    }

    return TabunganResponse(
      transaksi: transaksi,
      totalSimpan: totalSimpan,
      totalAmbil: totalAmbil,
      saldo: totalSimpan - totalAmbil,
      saldoLokasi: saldoLokasi,
    );
  }

  Future<int> _getCurrentTotalSaldo() async {
    final data = await getTabunganData();
    return data.saldo;
  }

  Future<bool> postTabungan(
    String type,
    String lokasi,
    int jumlah,
    String keterangan,
  ) async {
    try {
      final saldoSebelum = await _getCurrentTotalSaldo();
      final saldoSesudah =
          type == 'simpan' ? saldoSebelum + jumlah : saldoSebelum - jumlah;

      await _supabase.from('tabungans').insert({
        'user_id': _userId,
        'type': type,
        'lokasi': lokasi,
        'jumlah': jumlah,
        'keterangan': keterangan.isEmpty ? '-' : keterangan,
      });

      await _supabase.from('histories').insert({
        'user_id': _userId,
        'aksi': type,
        'lokasi': lokasi,
        'jumlah': jumlah,
        'saldo_sebelum': saldoSebelum,
        'saldo_sesudah': saldoSesudah,
        'keterangan': keterangan.isEmpty ? '-' : keterangan,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> updateTabungan(
    int id,
    String type,
    String lokasi,
    int jumlah,
    String keterangan,
  ) async {
    try {
      await _supabase.from('tabungans').update({
        'type': type,
        'lokasi': lokasi,
        'jumlah': jumlah,
        'keterangan': keterangan.isEmpty ? '-' : keterangan,
      }).eq('id', id);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteTabungan(int id) async {
    try {
      await _supabase.from('tabungans').delete().eq('id', id);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> postTransfer(String from, String to, int nominal) async {
    try {
      final saldoSebelum = await _getCurrentTotalSaldo();
      await _supabase.from('tabungans').insert([
        {
          'user_id': _userId,
          'type': 'ambil',
          'lokasi': from,
          'jumlah': nominal,
          'keterangan': 'Transfer ke $to',
        },
        {
          'user_id': _userId,
          'type': 'simpan',
          'lokasi': to,
          'jumlah': nominal,
          'keterangan': 'Transfer dari $from',
        },
      ]);

      await _supabase.from('histories').insert({
        'user_id': _userId,
        'aksi': 'ambil',
        'lokasi': '$from -> $to',
        'jumlah': nominal,
        'saldo_sebelum': saldoSebelum,
        'saldo_sesudah': saldoSebelum,
        'keterangan': 'Transfer saldo ($from ke $to)',
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  // --- HISTORIES & REKAP ---

  Future<List<HistoryModel>> getHistories() async {
    final response = await _supabase
        .from('histories')
        .select()
        .order('created_at', ascending: false);

    return (response as List)
        .map((e) => HistoryModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<HistoryModel>> getMonthlyHistories(int month, int year) async {
    final start = DateTime(year, month, 1).toUtc().toIso8601String();
    final end = DateTime(year, month + 1, 1).toUtc().toIso8601String();

    final response = await _supabase
        .from('histories')
        .select()
        .gte('created_at', start)
        .lt('created_at', end)
        .order('created_at', ascending: false);

    return (response as List)
        .map((e) => HistoryModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<MonthlyCashflow>> getYearlyCashflow(int year) async {
    final start = DateTime(year, 1, 1).toUtc().toIso8601String();
    final end = DateTime(year + 1, 1, 1).toUtc().toIso8601String();

    final response = await _supabase
        .from('tabungans')
        .select()
        .gte('created_at', start)
        .lt('created_at', end);

    final List<int> pemasukan = List.filled(12, 0);
    final List<int> pengeluaran = List.filled(12, 0);

    for (final raw in response as List) {
      final item = Tabungan.fromJson(raw as Map<String, dynamic>);
      final monthIdx = item.createdAt.toLocal().month - 1;
      if (monthIdx >= 0 && monthIdx < 12) {
        if (item.type == 'simpan') {
          pemasukan[monthIdx] += item.jumlah;
        } else {
          pengeluaran[monthIdx] += item.jumlah;
        }
      }
    }

    const labels = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];

    return List.generate(12, (i) {
      return MonthlyCashflow(
        month: i + 1,
        label: labels[i],
        pemasukan: pemasukan[i],
        pengeluaran: pengeluaran[i],
      );
    });
  }

  // --- LIST PEMBELIAN (WISHLIST) ---

  Future<List<PembelianModel>> getPembelianList() async {
    final response = await _supabase
        .from('list_pembelians')
        .select()
        .order('dibeli', ascending: true)
        .order('prioritas', ascending: true)
        .order('created_at', ascending: false);

    return (response as List)
        .map((e) => PembelianModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<bool> addPembelian({
    required String namaBarang,
    required int harga,
    required int prioritas,
  }) async {
    try {
      await _supabase.from('list_pembelians').insert({
        'user_id': _userId,
        'nama_barang': namaBarang,
        'harga': harga,
        'prioritas': prioritas,
        'dibeli': false,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deletePembelian(int id) async {
    try {
      await _supabase.from('list_pembelians').delete().eq('id', id);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<String?> beliItem({
    required PembelianModel item,
    required String lokasi,
  }) async {
    try {
      if (item.dibeli) return 'Barang sudah dibeli.';

      final tabunganData = await getTabunganData();
      if (tabunganData.saldo < item.harga) {
        return 'Total saldo tidak cukup untuk membeli barang ini.';
      }

      final saldoSebelum = tabunganData.saldo;
      final saldoSesudah = saldoSebelum - item.harga;
      final keterangan = 'Beli ${item.namaBarang}';

      await _supabase.from('tabungans').insert({
        'user_id': _userId,
        'type': 'ambil',
        'lokasi': lokasi,
        'jumlah': item.harga,
        'keterangan': keterangan,
      });

      await _supabase.from('histories').insert({
        'user_id': _userId,
        'aksi': 'ambil',
        'lokasi': lokasi,
        'jumlah': item.harga,
        'saldo_sebelum': saldoSebelum,
        'saldo_sesudah': saldoSesudah,
        'keterangan': keterangan,
      });

      await _supabase
          .from('list_pembelians')
          .update({'dibeli': true})
          .eq('id', item.id);

      return null;
    } catch (e) {
      return 'Gagal memproses pembelian: $e';
    }
  }

  // --- TEMPLATES ---

  Future<List<TemplateModel>> getTemplates() async {
    try {
      final response = await _supabase
          .from('templates')
          .select()
          .order('created_at', ascending: false);
      return (response as List)
          .map((e) => TemplateModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> postNewTemplate(int nominal, String keterangan) async {
    try {
      await _supabase.from('templates').insert({
        'user_id': _userId,
        'nominal': nominal,
        'keterangan': keterangan,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteTemplate(int id) async {
    try {
      await _supabase.from('templates').delete().eq('id', id);
      return true;
    } catch (_) {
      return false;
    }
  }
}
