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
            'dari' => [
                'nullable',
                'date_format:Y-m-d',
            ],
            'sampai' => [
                'nullable',
            'date_format:Y-m-d',
            ],
        ]);

    // Pastikan tanggal awal tidak melewati tanggal akhir.
        if (
            !empty($validated['dari']) &&
            !empty($validated['sampai']) &&
            $validated['dari'] > $validated['sampai']
        ) {
            return response()->json([
                'success' => false,
                'message' => 'Tanggal dari tidak boleh melebihi tanggal sampai.',
            ], 422);
        }

    // Query hanya mengambil transaksi milik user login.
        $query = $request->user()
            ->transaksi()
            ->with('kategori');

    // Filter jenis transaksi.
        if (!empty($validated['jenis'])) {
            $query->where(
                'jenis_transaksi',
                $validated['jenis']
            );
        }

    // Filter kategori.
        if (!empty($validated['id_kategori'])) {
            $query->where(
                'id_kategori',
                $validated['id_kategori']
            );
        }

    // Filter tanggal mulai.
        if (!empty($validated['dari'])) {
            $query->whereDate(
                'tanggal_transaksi',
                '>=',
                $validated['dari']
            );
        }

    // Filter tanggal akhir.
    if (!empty($validated['sampai'])) {
        $query->whereDate(
            'tanggal_transaksi',
            '<=',
            $validated['sampai']
        );
    }

    // Hitung jumlah transaksi setelah filter.
        $totalTampil = (clone $query)->count();

    // Ambil transaksi sesuai filter.
        $transaksi = $query
            ->orderByDesc('tanggal_transaksi')
            ->orderByDesc('id_transaksi')
            ->get();

        return response()->json([
            'success' => true,
                'message' => 'Daftar transaksi berhasil diambil.',
                'data' => $transaksi,
                'total_tampil' => $totalTampil,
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