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
        // ==========================================
        // 1. VALIDASI PARAMETER FRONTEND
        // ==========================================

        $validated = $request->validate([
            'bulan' => ['sometimes', 'required', 'date_format:Y-m'],
            'jenis' => ['nullable', 'in:pemasukan,pengeluaran'],
        ]);

        // Gunakan bulan sekarang jika frontend tidak mengirim bulan.
        $bulan = $validated['bulan'] ?? now()->format('Y-m');

        $jenis = $validated['jenis'] ?? null;

        // Ambil ID user yang sedang login melalui Sanctum.
        $user = $request->user();

        if (!$user) {
            return response()->json([
                'success' => false,
                'message' => 'Unauthenticated.',
            ], 401);
        }

        $userId = $user->id_user;

        // ==========================================
        // 2. RENTANG TANGGAL
        // ==========================================

        $tanggalAwal = Carbon::createFromFormat('!Y-m', $bulan)
            ->startOfMonth();

        $tanggalAkhir = $tanggalAwal->copy()
            ->endOfMonth();

        // ==========================================
        // 3. QUERY DASAR TRANSAKSI
        // ==========================================

        // Semua kolom menggunakan prefix transaksi.
        // Ini mencegah ambiguous column ketika JOIN.

        $query = DB::table('transaksi')
            ->where('transaksi.id_user', $userId)
            ->whereBetween('transaksi.tanggal_transaksi', [
                $tanggalAwal->toDateString(),
                $tanggalAkhir->toDateString(),
            ]);

        // ==========================================
        // 4. TOTAL PEMASUKAN
        // ==========================================

        $totalPemasukan = (clone $query)
            ->where('transaksi.jenis_transaksi', 'pemasukan')
            ->sum('transaksi.nominal');

        // ==========================================
        // 5. TOTAL PENGELUARAN
        // ==========================================

        $totalPengeluaran = (clone $query)
            ->where('transaksi.jenis_transaksi', 'pengeluaran')
            ->sum('transaksi.nominal');

        // ==========================================
        // 6. FILTER JENIS TRANSAKSI
        // ==========================================

        $filteredQuery = clone $query;

        if ($jenis !== null) {
            $filteredQuery->where(
                'transaksi.jenis_transaksi',
                $jenis
            );
        }

        // ==========================================
        // 7. TOTAL DAN JUMLAH TRANSAKSI
        // ==========================================

        $total = (clone $filteredQuery)
            ->sum('transaksi.nominal');

        $jumlahTransaksi = (clone $filteredQuery)
            ->count('transaksi.id_transaksi');

        // ==========================================
        // 8. RINCIAN TRANSAKSI BERDASARKAN KATEGORI
        // ==========================================

        $kategori = (clone $filteredQuery)
            ->join(
                'kategori',
                'transaksi.id_kategori',
                '=',
                'kategori.id_kategori'
            )
            ->select([
                'kategori.id_kategori',
                'kategori.nama_kategori',
                'transaksi.jenis_transaksi',
            ])
            ->selectRaw(
                'SUM(transaksi.nominal) AS total'
            )
            ->groupBy(
                'kategori.id_kategori',
                'kategori.nama_kategori',
                'transaksi.jenis_transaksi'
            )
            ->orderByDesc('total')
            ->get();

        // ==========================================
        // 9. HITUNG PERSENTASE KATEGORI
        // ==========================================

        $kategori = $kategori->map(function ($item) use ($total) {

            $persen = $total > 0
                ? ((float) $item->total / (float) $total) * 100
                : 0;

            return [
                'id_kategori' => (int) $item->id_kategori,
                'nama_kategori' => $item->nama_kategori,
                'jenis' => $item->jenis_transaksi,
                'total' => (float) $item->total,
                'persen' => round($persen, 1),
            ];
        });

        // ==========================================
        // 10. DAFTAR BULAN YANG MEMILIKI TRANSAKSI
        // ==========================================

        $driver = DB::connection()->getDriverName();

        if ($driver === 'sqlite') {

            $formatBulan = "strftime(
                '%Y-%m',
                transaksi.tanggal_transaksi
            )";

        } else {

            $formatBulan = "DATE_FORMAT(
                transaksi.tanggal_transaksi,
                '%Y-%m'
            )";
        }

        $daftarBulan = DB::table('transaksi')
            ->where('transaksi.id_user', $userId)
            ->selectRaw("$formatBulan AS bulan")
            ->distinct()
            ->orderByDesc('bulan')
            ->pluck('bulan')
            ->values();

        // ==========================================
        // 11. RESPONSE JSON UNTUK FRONTEND
        // ==========================================

        return response()->json([
            'success' => true,
            'message' => 'Data statistik berhasil diambil.',

            'data' => [
                'bulan' => $bulan,

                'daftar_bulan' => $daftarBulan,

                'total' => (float) $total,

                'jumlah_transaksi' => (int) $jumlahTransaksi,

                'total_pemasukan' => (float) $totalPemasukan,

                'total_pengeluaran' => (float) $totalPengeluaran,

                'kategori' => $kategori->values(),
            ],
        ]);
    }
}
