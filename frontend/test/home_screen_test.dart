import 'dart:async';

import 'package:finflow_app/screens/home/home_screen.dart';
import 'package:finflow_app/services/api_client.dart';
import 'package:finflow_app/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers/fakes.dart';

Map<String, dynamic> _tx(
  int id,
  String judul,
  String jenis,
  String nominal,
  String kategori,
) =>
    {
      'id_transaksi': id,
      'id_user': 1,
      'id_kategori': 1,
      'jenis_transaksi': jenis,
      'nama_transaksi': judul,
      'nominal': nominal,
      'tanggal_transaksi': '2026-11-17T00:00:00.000000Z',
      'catatan': null,
      'kategori': {'nama_kategori': kategori},
    };

Map<String, dynamic> _ringkasan(List<Map<String, dynamic>> terbaru) => {
      'saldo': 2350000,
      'total_pemasukan': 2500000,
      'total_pengeluaran': 150000,
      'transaksi_terbaru': terbaru,
    };

const _ringkasanKosong = {
  'saldo': 0,
  'total_pemasukan': 0,
  'total_pengeluaran': 0,
  'transaksi_terbaru': <Map<String, dynamic>>[],
};

/// Server palsu: menjawab /login, /kategori, /ringkasan, dan /transaksi.
class _FakeServer {
  bool gagal = false; // true = semua endpoint data membalas 500
  Completer<void>? tahan; // bila diisi, endpoint data menunggu sampai selesai
  Map<String, dynamic> ringkasan = _ringkasanKosong;
  List<Map<String, dynamic>> transaksi = [];

  Future<http.Response> handle(http.Request req) async {
    final path = req.url.path;
    if (path.endsWith('/login')) {
      return jsonResponse({
        'data': {
          'token': 'abc',
          'user': {'id_user': 1, 'username': 'reyan', 'foto_profil_url': null},
        },
      }, 200);
    }
    if (tahan != null) await tahan!.future;
    if (gagal) {
      return jsonResponse({'message': 'Server sedang bermasalah.'}, 500);
    }
    if (path.endsWith('/kategori')) return jsonResponse({'data': []}, 200);
    if (path.endsWith('/ringkasan')) {
      return jsonResponse({'data': ringkasan}, 200);
    }
    if (path.endsWith('/transaksi')) {
      return jsonResponse({'data': transaksi}, 200);
    }
    return jsonResponse({'message': 'Tidak ditemukan'}, 404);
  }
}

/// Login lewat server palsu, lalu tampilkan HomeScreen.
Future<AppState> _bukaBeranda(WidgetTester tester, _FakeServer server) async {
  // Layar tinggi supaya seluruh isi Beranda terlihat.
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final state = AppState(
    apiClient: ApiClient(
      client: MockClient(server.handle),
      tokenStorage: FakeTokenStorage(),
    ),
  );
  addTearDown(state.dispose);

  // login() memanggil jaringan (async nyata), jadi dijalankan lewat runAsync.
  await tester.runAsync(() => state.login('reyan', 'rahasia'));

  await tester.pumpWidget(
    AppStateScope(
      appState: state,
      child: const MaterialApp(home: HomeScreen()),
    ),
  );
  return state;
}

void main() {
  testWidgets('ada data: nama, saldo, ringkasan, dan transaksi tampil',
      (tester) async {
    final server = _FakeServer()
      ..ringkasan = _ringkasan([
        _tx(1, 'Gaji Desember', 'pemasukan', '2000000.00', 'Gaji'),
        _tx(2, 'Makan siang', 'pengeluaran', '50000.00', 'Makanan'),
      ]);
    await _bukaBeranda(tester, server);

    expect(find.text('reyan'), findsOneWidget);
    expect(find.text('Rp. 2.350.000'), findsOneWidget); // saldo
    expect(find.text('+Rp 2.500.000'), findsOneWidget); // total pemasukan
    expect(find.text('-Rp 150.000'), findsOneWidget); // total pengeluaran
    expect(find.text('Gaji Desember'), findsOneWidget);
    expect(find.text('Makan siang'), findsOneWidget);
    expect(find.text('Belum ada transaksi'), findsNothing);
    expect(find.text('Coba lagi'), findsNothing);
  });

  testWidgets('data kosong: tampil "Belum ada transaksi" dan saldo nol',
      (tester) async {
    await _bukaBeranda(tester, _FakeServer());

    expect(find.text('Belum ada transaksi'), findsOneWidget);
    expect(find.text('Rp. 0'), findsOneWidget);
    expect(find.text('Coba lagi'), findsNothing);
  });

  testWidgets('server error: banner tampil, tidak ada angka atau teks palsu',
      (tester) async {
    final server = _FakeServer()..gagal = true;
    await _bukaBeranda(tester, server);

    expect(find.text('Server sedang bermasalah.'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
    // Tidak boleh tampil "Belum ada transaksi" berdampingan dengan error.
    expect(find.text('Belum ada transaksi'), findsNothing);
    expect(find.text('Rp. 0'), findsOneWidget);
  });

  testWidgets('tombol "Coba lagi": memuat ulang dan banner hilang',
      (tester) async {
    final server = _FakeServer()..gagal = true;
    await _bukaBeranda(tester, server);
    expect(find.text('Coba lagi'), findsOneWidget);

    // Server pulih.
    server
      ..gagal = false
      ..ringkasan = _ringkasan([
        _tx(1, 'Gaji Desember', 'pemasukan', '2000000.00', 'Gaji'),
      ]);

    await tester.tap(find.text('Coba lagi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Coba lagi'), findsNothing);
    expect(find.text('Server sedang bermasalah.'), findsNothing);
    expect(find.text('Gaji Desember'), findsOneWidget);
  });

  testWidgets('saat memuat ulang dan belum ada data: tampil spinner',
      (tester) async {
    final server = _FakeServer();
    final state = await _bukaBeranda(tester, server);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    // Server dibuat menunggu, lalu muat ulang.
    final gerbang = Completer<void>();
    server.tahan = gerbang;
    unawaited(state.refreshAll());
    await tester.pump(); // JANGAN pumpAndSettle: spinner beranimasi terus

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Belum ada transaksi'), findsNothing);

    // Server menjawab.
    server.tahan = null;
    gerbang.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Belum ada transaksi'), findsOneWidget);
  });

  testWidgets('"Lihat Semua" pindah ke tab Riwayat', (tester) async {
    final state = await _bukaBeranda(tester, _FakeServer());
    expect(state.activeNavIndex, 0);

    await tester.tap(find.text('Lihat Semua'));
    await tester.pump();

    expect(state.activeNavIndex, 1);
  });
}