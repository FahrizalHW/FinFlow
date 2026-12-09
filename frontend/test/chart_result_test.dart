import 'package:finflow_app/models/chart_result.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ChartResult.fromJson', () {
    final json = <String, dynamic>{
      'bulan': '2026-11',
      'daftar_bulan': ['2026-11', '2026-10'],
      'total': 2150000,
      'jumlah_transaksi': 3,
      'total_pemasukan': '2000000.00', // backend boleh mengirim teks
      'total_pengeluaran': 150000,
      'kategori': [
        {
          'id_kategori': 1,
          'nama_kategori': 'Gaji',
          'jenis': 'pemasukan',
          'total': 2000000,
          'persen': 93.0,
        },
        {
          'id_kategori': 3,
          'nama_kategori': 'Makanan',
          'jenis': 'pengeluaran',
          'total': '150000.00',
          'persen': '7.0',
        },
      ],
    };

    test('membaca bulan, daftar bulan, dan jumlah transaksi', () {
      final r = ChartResult.fromJson(json);
      expect(r.month, '2026-11');
      expect(r.availableMonths, ['2026-11', '2026-10']);
      expect(r.transactionCount, 3);
      expect(r.total, 2150000);
    });

    test('angka berbentuk teks dibaca sebagai angka', () {
      final r = ChartResult.fromJson(json);
      expect(r.totalIncome, 2000000.0);
      expect(r.totalExpense, 150000.0);
      expect(r.categories[1].total, 150000.0);
      expect(r.categories[1].percent, 7.0);
    });

    test('rincian kategori dibaca lengkap', () {
      final c = ChartResult.fromJson(json).categories.first;
      expect(c.id, 1);
      expect(c.name, 'Gaji');
      expect(c.type, 'pemasukan');
      expect(c.percent, 93.0);
    });

    test('bulan tanpa transaksi menghasilkan kategori kosong', () {
      final empty = Map<String, dynamic>.from(json)
        ..['kategori'] = []
        ..['jumlah_transaksi'] = 0
        ..['total'] = 0;
      final r = ChartResult.fromJson(empty);
      expect(r.categories, isEmpty);
      expect(r.transactionCount, 0);
    });
  });
}