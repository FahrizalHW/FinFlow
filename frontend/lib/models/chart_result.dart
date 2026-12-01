/// Satu baris rincian kategori dari backend.
class ChartCategory {
  final int id;
  final String name;
  final String type; // 'pemasukan' atau 'pengeluaran'
  final double total;

  /// Persentase terhadap total, sudah dihitung backend (mis. 93.0 atau 4.7).
  final double percent;

  const ChartCategory({
    required this.id,
    required this.name,
    required this.type,
    required this.total,
    required this.percent,
  });

  factory ChartCategory.fromJson(Map<String, dynamic> json) {
    return ChartCategory(
      id: json['id_kategori'] as int,
      name: json['nama_kategori'] as String,
      type: json['jenis'] as String,
      total: _toDouble(json['total']),
      percent: _toDouble(json['persen']),
    );
  }
}

/// Data halaman Chart dari backend. Semua angka sudah dihitung server;
/// frontend hanya membaca dan menampilkannya.
class ChartResult {
  /// Bulan yang sedang ditampilkan, format "YYYY-MM".
  final String month;

  /// Bulan yang bisa dipilih, format "YYYY-MM", terbaru di atas.
  final List<String> availableMonths;

  final double total;
  final int transactionCount;
  final double totalIncome;
  final double totalExpense;
  final List<ChartCategory> categories;

  const ChartResult({
    required this.month,
    required this.availableMonths,
    required this.total,
    required this.transactionCount,
    required this.totalIncome,
    required this.totalExpense,
    required this.categories,
  });

  factory ChartResult.fromJson(Map<String, dynamic> json) {
    return ChartResult(
      month: json['bulan'] as String,
      availableMonths: (json['daftar_bulan'] as List).cast<String>(),
      total: _toDouble(json['total']),
      transactionCount: json['jumlah_transaksi'] as int,
      totalIncome: _toDouble(json['total_pemasukan']),
      totalExpense: _toDouble(json['total_pengeluaran']),
      categories: (json['kategori'] as List)
          .map((e) => ChartCategory.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Backend bisa mengirim angka sebagai teks (mis. "50000.00").
double _toDouble(dynamic v) =>
    v is num ? v.toDouble() : double.parse(v.toString());