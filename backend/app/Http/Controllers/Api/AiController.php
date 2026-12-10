<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\FinFlowAiService;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\DB;
use Throwable;

class AiController extends Controller
{
    public function __construct(
        private FinFlowAiService $aiService
    ) {}

    public function tanya(Request $request)
    {
        // Validasi pertanyaan dan riwayat percakapan.
        $validated = $request->validate([
            'pertanyaan' => [
                'required',
                'string',
                'max:2000',
            ],

            'riwayat' => [
                'nullable',
                'array',
                'max:10',
            ],

            'riwayat.*.role' => [
                'required',
                'in:user,assistant',
            ],

            'riwayat.*.content' => [
                'required',
                'string',
                'max:2000',
            ],
        ]);

        // User diambil dari token Sanctum.
        $user = $request->user();

        try {
            // Ambil data keuangan pengguna.
            $financialData = $this->getFinancialData(
                $user->id_user
            );

            // Batasi riwayat percakapan.
            $history = array_slice(
                $validated['riwayat'] ?? [],
                -10
            );

            // Minta AI membuat jawaban.
            $answer = $this->aiService->generateAnswer(
                $validated['pertanyaan'],
                $financialData,
                $history
            );

            // AI menandai pertanyaan di luar topik dengan penanda khusus.
            if (str_contains($answer, FinFlowAiService::MARKER_DI_LUAR_TOPIK)) {
                return response()->json([
                    'success' => true,
                    'message' => 'Pertanyaan di luar topik.',
                    'data' => [
                        'jawaban' => 'Maaf, aku hanya bisa membantu seputar keuanganmu, '
                            . 'seperti pemasukan, pengeluaran, dan saran mengelola uang. '
                            . 'Coba tanyakan hal itu ya!',
                        'di_luar_topik' => true,
                    ],
                ]);
            }

            return response()->json([
                'success' => true,
                'message' => 'Jawaban AI berhasil dibuat.',
                'data' => [
                    'jawaban' => $answer,
                    'di_luar_topik' => false,
                ],
            ]);

        } catch (\Throwable $e) {

            Log::error('FinFlow AI Error', [
                'user_id' => $user->id_user,
                'error' => $e->getMessage(),
                'file' => $e->getFile(),
                'line' => $e->getLine(),
            ]);

            return response()->json([
                'success' => false,
                'message' => 'AI sedang tidak dapat menjawab. Silakan coba beberapa saat lagi.',
            ], 503);
        }

    }

    private function getFinancialData(int $userId): array
    {
        $now = now();

        $startMonth = $now->copy()
            ->startOfMonth();

        $endMonth = $now->copy()
            ->endOfMonth();

        // Semua transaksi milik user pada bulan berjalan.
        $currentQuery = DB::table('transaksi')
            ->where('id_user', $userId)
            ->whereBetween('tanggal_transaksi', [
                $startMonth->toDateString(),
                $endMonth->toDateString(),
            ]);

        $pemasukan = (clone $currentQuery)
            ->where('jenis_transaksi', 'pemasukan')
            ->sum('nominal');

        $pengeluaran = (clone $currentQuery)
            ->where('jenis_transaksi', 'pengeluaran')
            ->sum('nominal');

        // Saldo bersih berdasarkan transaksi bulan berjalan.
        $saldoBulanIni = (float) $pemasukan
            - (float) $pengeluaran;

        // Rekap enam bulan terakhir.
        $rekapBulanan = [];

        for ($i = 5; $i >= 0; $i--) {
            $month = $now->copy()
                ->startOfMonth()
                ->subMonths($i);

            $end = $month->copy()->endOfMonth();

            $query = DB::table('transaksi')
                ->where('id_user', $userId)
                ->whereBetween('tanggal_transaksi', [
                    $month->toDateString(),
                    $end->toDateString(),
                ]);

            $income = (clone $query)
                ->where('jenis_transaksi', 'pemasukan')
                ->sum('nominal');

            $expense = (clone $query)
                ->where('jenis_transaksi', 'pengeluaran')
                ->sum('nominal');

            $rekapBulanan[] = [
                'bulan' => $month->format('Y-m'),
                'pemasukan' => (float) $income,
                'pengeluaran' => (float) $expense,
                'saldo' => (float) $income - (float) $expense,
            ];
        }

        // Pengeluaran berdasarkan kategori bulan berjalan.
        $kategoriPengeluaran = DB::table('transaksi')
            ->join(
                'kategori',
                'transaksi.id_kategori',
                '=',
                'kategori.id_kategori'
            )
            ->where('transaksi.id_user', $userId)
            ->where(
                'transaksi.jenis_transaksi',
                'pengeluaran'
            )
            ->whereBetween('transaksi.tanggal_transaksi', [
                $startMonth->toDateString(),
                $endMonth->toDateString(),
            ])
            ->select(
                'kategori.nama_kategori'
            )
            ->selectRaw(
                'SUM(transaksi.nominal) as total'
            )
            ->groupBy('kategori.id_kategori', 'kategori.nama_kategori')
            ->orderByDesc('total')
            ->get();

        // Ambil maksimal 20 transaksi terbaru.
        $transaksiTerbaru = DB::table('transaksi')
            ->join(
                'kategori',
                'transaksi.id_kategori',
                '=',
                'kategori.id_kategori'
            )
            ->where('transaksi.id_user', $userId)
            ->select(
                'transaksi.nama_transaksi',
                'transaksi.jenis_transaksi',
                'transaksi.nominal',
                'transaksi.tanggal_transaksi',
                'kategori.nama_kategori'
            )
            ->orderByDesc('transaksi.tanggal_transaksi')
            ->orderByDesc('transaksi.id_transaksi')
            ->limit(20)
            ->get()
            ->map(fn ($item) => [
                'nama_transaksi' => $item->nama_transaksi,
                'jenis' => $item->jenis_transaksi,
                'nominal' => (float) $item->nominal,
                'tanggal' => $item->tanggal_transaksi,
                'kategori' => $item->nama_kategori,
            ]);

        return [
            'bulan_sekarang' => $now->format('Y-m'),

            'ringkasan_bulan_ini' => [
                'total_pemasukan' => (float) $pemasukan,
                'total_pengeluaran' => (float) $pengeluaran,
                'saldo_bersih' => $saldoBulanIni,
                'jumlah_transaksi' => (clone $currentQuery)->count(),
            ],

            'rekap_enam_bulan' => $rekapBulanan,

            'pengeluaran_per_kategori' => $kategoriPengeluaran,

            'transaksi_terbaru' => $transaksiTerbaru,
        ];
    }
}