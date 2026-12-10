<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Kategori;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class TransaksiController extends Controller
{
    

    public function index(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'jenis' => [
                'nullable',
                'in:pemasukan,pengeluaran',
            ],
            'id_kategori' => [
                'nullable',
                'integer',
            ],
            'kategori' => [
                'nullable',
                'string',
                'max:255',
            ],
            'dari' => [
                'nullable',
                'date_format:Y-m-d',
            ],
            'sampai' => [
                'nullable',
                'date_format:Y-m-d',
            ],
        ]);

        if (
            !empty($validated['dari']) &&
            !empty($validated['sampai']) &&
            $validated['dari'] > $validated['sampai']
        ) {
            return response()->json([
                'success' => false,
                'message' => 'Tanggal awal tidak boleh melebihi tanggal akhir.',
            ], 422);
        }

        $query = $request->user()
            ->transaksi()
            ->with('kategori');

        if (!empty($validated['jenis'])) {
            $query->where(
                'jenis_transaksi',
                $validated['jenis']
            );
        }

        if (!empty($validated['id_kategori'])) {
            $query->where(
                'id_kategori',
                $validated['id_kategori']
            );
        }

        if (!empty($validated['kategori'])) {
            $query->whereHas('kategori', function ($q) use ($validated) {
                $q->where(
                    'nama_kategori',
                    $validated['kategori']
                );
            });
        }

        if (!empty($validated['dari'])) {
            $query->whereDate(
                'tanggal_transaksi',
                '>=',
                $validated['dari']
            );
        }

        if (!empty($validated['sampai'])) {
            $query->whereDate(
                'tanggal_transaksi',
                '<=',
                $validated['sampai']
            );
        }

        $transaksi = $query
            ->orderByDesc('tanggal_transaksi')
            ->orderByDesc('id_transaksi')
            ->get();

        // Tab Semua menghitung saldo bersih hasil filter.
        // Tab jenis menghitung nominal sesuai jenis hasil filter.
        $totalTampil = $validated['jenis'] ?? null;

        if ($totalTampil === 'pemasukan') {
            $nominalTampil = (float) $transaksi->sum('nominal');
        } elseif ($totalTampil === 'pengeluaran') {
            $nominalTampil = (float) $transaksi->sum('nominal');
        } else {
            $nominalPemasukan = (float) $transaksi
                ->where('jenis_transaksi', 'pemasukan')
                ->sum('nominal');

            $nominalPengeluaran = (float) $transaksi
                ->where('jenis_transaksi', 'pengeluaran')
                ->sum('nominal');

            $nominalTampil = $nominalPemasukan - $nominalPengeluaran;
        }

        return response()->json([
            'success' => true,
            'message' => 'Daftar transaksi berhasil diambil.',
            'data' => $transaksi,
            'total_tampil' => $nominalTampil,
            'jumlah_tampil' => $transaksi->count(),
        ]);
    }



    public function store(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'id_kategori' => [
                'required',
                'integer',
                Rule::exists('kategori', 'id_kategori')
                    ->where(fn ($query) => $query->where('id_user', $request->user()->id_user)),
            ],
            'nama_transaksi' => ['required', 'string', 'max:255'],
            'jenis_transaksi' => ['required', 'in:pemasukan,pengeluaran'],
            'tanggal_transaksi' => ['required', 'date'],
            'nominal' => ['required', 'numeric', 'gt:0'],
            'catatan' => ['nullable', 'string'],
        ]);

        $kategori = Kategori::where('id_user', $request->user()->id_user)
            ->findOrFail($validated['id_kategori']);

        if ($kategori->jenis_kategori !== $validated['jenis_transaksi']) {
            return response()->json([
                'success' => false,
                'message' => 'Jenis transaksi harus sesuai dengan jenis kategori.',
            ], 422);
        }

        // id_user berasal dari token login, bukan dari input pengguna.
        $transaksi = $request->user()->transaksi()->create($validated);
        $transaksi->load('kategori');

        return response()->json([
            'success' => true,
            'message' => 'Transaksi berhasil ditambahkan.',
            'data' => $transaksi,
        ], 201);
    }

    public function show(Request $request, string $id): JsonResponse
    {
        $transaksi = $request->user()
            ->transaksi()
            ->with('kategori')
            ->findOrFail($id);

        return response()->json([
            'success' => true,
            'message' => 'Detail transaksi berhasil diambil.',
            'data' => $transaksi,
        ]);
    }

    public function update(Request $request, string $id): JsonResponse
    {
        $transaksi = $request->user()
            ->transaksi()
            ->findOrFail($id);

        $validated = $request->validate([
            'id_kategori' => [
                'sometimes',
                'required',
                'integer',
                Rule::exists('kategori', 'id_kategori')
                    ->where(fn ($query) => $query->where('id_user', $request->user()->id_user)),
            ],
            'nama_transaksi' => ['sometimes', 'required', 'string', 'max:255'],
            'jenis_transaksi' => ['sometimes', 'required', 'in:pemasukan,pengeluaran'],
            'tanggal_transaksi' => ['sometimes', 'required', 'date'],
            'nominal' => ['sometimes', 'required', 'numeric', 'gt:0'],
            'catatan' => ['sometimes', 'nullable', 'string'],
        ]);

        $kategoriId = $validated['id_kategori'] ?? $transaksi->id_kategori;
        $jenisTransaksi = $validated['jenis_transaksi'] ?? $transaksi->jenis_transaksi;

        $kategori = Kategori::where('id_user', $request->user()->id_user)
            ->findOrFail($kategoriId);

        if ($kategori->jenis_kategori !== $jenisTransaksi) {
            return response()->json([
                'success' => false,
                'message' => 'Jenis transaksi harus sesuai dengan jenis kategori.',
            ], 422);
        }

        $transaksi->update($validated);
        $transaksi->load('kategori');

        return response()->json([
            'success' => true,
            'message' => 'Transaksi berhasil diperbarui.',
            'data' => $transaksi,
        ]);
    }

    public function destroy(Request $request, string $id): JsonResponse
    {
        $transaksi = $request->user()
            ->transaksi()
            ->findOrFail($id);

        $transaksi->delete();

        return response()->json([
            'success' => true,
            'message' => 'Transaksi berhasil dihapus.',
        ]);
    }
}