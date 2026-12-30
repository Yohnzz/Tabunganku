class PembelianModel {
  final int id;
  final String namaBarang;
  final int harga;
  final int prioritas;
  final bool dibeli;
  final DateTime createdAt;

  PembelianModel({
    required this.id,
    required this.namaBarang,
    required this.harga,
    required this.prioritas,
    required this.dibeli,
    required this.createdAt,
  });

  String get prioritasLabel {
    switch (prioritas) {
      case 1:
        return 'Wajib';
      case 2:
        return 'Penting';
      default:
        return 'Opsional';
    }
  }

  factory PembelianModel.fromJson(Map<String, dynamic> json) {
    return PembelianModel(
      id: json['id'] as int,
      namaBarang: (json['nama_barang'] ?? '') as String,
      harga: (json['harga'] ?? 0) as int,
      prioritas: (json['prioritas'] ?? 1) as int,
      dibeli: (json['dibeli'] ?? false) as bool,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class MonthlyCashflow {
  final int month;
  final String label;
  final int pemasukan;
  final int pengeluaran;

  MonthlyCashflow({
    required this.month,
    required this.label,
    required this.pemasukan,
    required this.pengeluaran,
  });
}

class RekapResponse {
  final List<dynamic> histories;
  final int pemasukan;
  final int pengeluaran;
  final int selisih;

  RekapResponse({
    required this.histories,
    required this.pemasukan,
    required this.pengeluaran,
    required this.selisih,
  });
}
