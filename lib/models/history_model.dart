class HistoryModel {
  final int id;
  final String aksi;
  final String lokasi;
  final int jumlah;
  final int saldoSebelum;
  final int saldoSesudah;
  final String keterangan;
  final DateTime createdAt;

  HistoryModel({
    required this.id,
    required this.aksi,
    required this.lokasi,
    required this.jumlah,
    required this.saldoSebelum,
    required this.saldoSesudah,
    required this.keterangan,
    required this.createdAt,
  });

  factory HistoryModel.fromJson(Map<String, dynamic> json) {
    return HistoryModel(
      id: json['id'] as int,
      aksi: (json['aksi'] ?? 'simpan') as String,
      lokasi: (json['lokasi'] ?? 'Dompet') as String,
      jumlah: (json['jumlah'] ?? 0) as int,
      saldoSebelum: (json['saldo_sebelum'] ?? 0) as int,
      saldoSesudah: (json['saldo_sesudah'] ?? 0) as int,
      keterangan: (json['keterangan'] ?? '-') as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
