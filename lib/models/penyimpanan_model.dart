class PenyimpananModel {
  final int id;
  final String namaPenyimpanan;
  final String? deskripsi;
  final int urutan;

  PenyimpananModel({
    required this.id,
    required this.namaPenyimpanan,
    this.deskripsi,
    required this.urutan,
  });

  factory PenyimpananModel.fromJson(Map<String, dynamic> json) {
    return PenyimpananModel(
      id: json['id'],
      namaPenyimpanan: json['nama_penyimpanan'],
      deskripsi: json['deskripsi'],
      urutan: json['urutan'] ?? 0,
    );
  }
}
