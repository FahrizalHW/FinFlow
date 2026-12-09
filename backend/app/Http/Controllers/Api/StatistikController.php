<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Carbon;

class StatistikController extends Controller
{
    public function index(Request $request)
    {
        // Validasi parameter dari frontend.
        $validated = $request->validate([
            'bulan' => ['sometimes', 'required', 'date_format:Y-m'],
            'jenis' => ['nullable', 'in:pemasukan,pengeluaran'],
        ]);

        // Jika bulan tidak dikirim, gunakan bulan sekarang.
        $bulan = $validated['bulan'] ?? now()->format('Y-m');
        $jenis = $validated['jenis'] ?? null;

        // Ambil ID user berdasarkan token Sanctum.
        $userId = $request->user()->id_user;

        $tanggalAwal = Carbon::createFromFormat('!Y-m', $bulan)
            ->startOfMonth();

        $tanggalAkhir = $tanggalAwal->copy()->endOfMonth();

        // Query transaksi milik user pada bulan yang dipilih.
        $query = DB::table('transaksi')
            ->where('id_user', $userId)
            ->whereBetween('tanggal_transaksi', [
                $tanggalAwal->toDateString(),
                $tanggalAkhir->toDateString(),
            ]);

        // Total pemasukan bulan tersebut.
        $totalPemasukan = (clone $query)
            ->where('jenis_transaksi', 'pemasukan')
            ->sum('nominal');

        // Total pengeluaran bulan tersebut.
        $totalPengeluaran = (clone $query)
            ->where('jenis_transaksi', 'pengeluaran')
            ->sum('nominal');

        // Terapkan filter tab jika frontend memilih jenis transaksi.
        $filteredQuery = clone $query;

        if ($jenis !== null) {
            $filteredQuery->where('jenis_transaksi', $jenis);
        }

        // Total nominal transaksi sesuai tab.
        $total = (clone $filteredQuery)->sum('nominal');

        // Jumlah transaksi sesuai tab.
        $jumlahTransaksi = (clone $filteredQuery)->count();

        // Ambil rincian transaksi berdasarkan kategori.
        $kategori = (clone $filteredQuery)
            ->join(
                'kategori',
                'transaksi.id_kategori',
                '=',
                'kategori.id_kategori'
            )
            ->select(
                'kategori.id_kategori',
                'kategori.nama_kategori',
                'transaksi.jenis_transaksi'
            )
            ->selectRaw('SUM(transaksi.nominal) as total')
            ->groupBy(
                'kategori.id_kategori',
                'kategori.nama_kategori',
                'transaksi.jenis_transaksi'
            )
            ->orderByDesc('total')
            ->get();

        // Hitung persentase masing-masing kategori.
        $kategori = $kategori->map(function ($item) use ($total) {
            $persen = $total > 0
                ? ((float) $item->total / (float) $total) * 100
                : 0;

            return [
                'id_kategori' => (int) $item->id_kategori,
                'nama_kategori' => $item->nama_kategori,
                'jenis' => $item->jenis_transaksi,
                'total' => (float) $item->total,
                'persen' => round($persen, 2),
            ];
        });

        // Ambil bulan yang memiliki transaksi milik user.
        // Format berbeda untuk MySQL dan SQLite.
        $driver = DB::connection()->getDriverName();

        $formatBulan = $driver === 'sqlite'
            ? "strftime('%Y-%m', tanggal_transaksi)"
            : "DATE_FORMAT(tanggal_transaksi, '%Y-%m')";

        $daftarBulan = DB::table('transaksi')
            ->where('id_user', $userId)
            ->selectRaw("$formatBulan as bulan")
            ->distinct()
            ->orderByDesc('bulan')
            ->pluck('bulan')
            ->values();

        // Pastikan bulan sekarang tetap tersedia.
        $bulanSekarang = now()->format('Y-m');

        if (!$daftarBulan->contains($bulanSekarang)) {
            $daftarBulan->prepend($bulanSekarang);
        }

        // Pastikan bulan yang sedang dipilih juga tersedia.
        if (!$daftarBulan->contains($bulan)) {
            $daftarBulan->push($bulan);
        }

        return response()->json([
            'success' => true,
            'message' => 'Data statistik berhasil diambil.',
            'data' => [
                'bulan' => $bulan,
                'daftar_bulan' => $daftarBulan->values(),
                'total' => (float) $total,
                'jumlah_transaksi' => (int) $jumlahTransaksi,
                'total_pemasukan' => (float) $totalPemasukan,
                'total_pengeluaran' => (float) $totalPengeluaran,
                'kategori' => $kategori->values(),
            ],
        ]);
    }
}