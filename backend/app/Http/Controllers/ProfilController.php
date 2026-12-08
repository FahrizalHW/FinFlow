<?php

namespace App\Http\Controllers;

use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;

class ProfilController extends Controller
{
    public function update(Request $request): JsonResponse
    {
        $user = $request->user();

        // Foto profil memang dikelola lokal oleh Flutter, bukan diunggah ke API.
        $validated = $request->validate([
            'username' => [
                'required',
                'string',
                'min:3',
                'max:255',
                Rule::unique('users', 'username')->ignore($user->id_user, 'id_user'),
            ],
            'password' => ['sometimes', 'nullable', 'string', 'min:8', 'confirmed'],
        ]);

        $user->username = trim($validated['username']);

        if (!empty($validated['password'])) {
            $user->password = $validated['password'];
        }

        $user->save();

        return response()->json([
            'success' => true,
            'message' => 'Profil berhasil diperbarui.',
            'data' => [
                'user' => $user->fresh(),
            ],
        ]);
    }
    public function uploadFoto(Request $request): JsonResponse
{
    $request->validate([
        'foto_profil' => ['required', 'image', 'mimes:jpg,jpeg,png,webp', 'max:2048'],
    ]);

    $user = $request->user();

    // Hapus foto lama jika tersedia
    if ($user->foto_profil) {
        Storage::disk('public')->delete($user->foto_profil);
    }

    // Simpan foto baru
    $path = $request->file('foto_profil')->store('foto-profil', 'public');

    // Simpan lokasi foto ke database
    $user->foto_profil = $path;
    $user->save();

    return response()->json([
        'success' => true,
        'message' => 'Foto profil berhasil diunggah.',
        'data' => [
            'foto_profil' => $path,
        ],
    ]);
}
    public function hapusFoto(Request $request): JsonResponse
{
    $user = $request->user();

    if ($user->foto_profil) {
        Storage::disk('public')->delete($user->foto_profil);

        $user->foto_profil = null;
        $user->save();
    }

    return response()->json([
        'success' => true,
        'message' => 'Foto profil berhasil dihapus.',
    ]);
}
}