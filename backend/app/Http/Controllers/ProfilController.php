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
        $validated = $request->validate([
            'foto_profil' => [
                'required',
                'image',
                'mimes:jpg,jpeg,png,webp',
                'max:2048',
            ],
        ]);

        $user = $request->user();

        $path = $request->file('foto_profil')
            ->store('profil', 'public');

        if (!$path) {
            return response()->json([
                'success' => false,
                'message' => 'Foto profil gagal disimpan.',
            ], 500);
        }

        $fotoLama = $user->foto_profil;

        $user->foto_profil = $path;
        $user->save();

        if ($fotoLama) {
            Storage::disk('public')->delete($fotoLama);
        }

        $user = $user->fresh();

        return response()->json([
            'success' => true,
            'message' => 'Foto profil berhasil diperbarui.',
            'data' => [
                'user' => [
                    'id_user' => $user->id_user,
                    'username' => $user->username,
                    'foto_profil_url' => $user->foto_profil_url,
                ],
            ],
        ]);
    }


 
    public function hapusFoto(Request $request): JsonResponse
    {
        $user = $request->user();

        $fotoLama = $user->foto_profil;

        // Kosongkan foto profil di database.
        $user->foto_profil = null;
        $user->save();

        // Hapus file lama dari storage.
        if ($fotoLama) {
            Storage::disk('public')->delete($fotoLama);
        }

        $user = $user->fresh();

        return response()->json([
            'success' => true,
            'message' => 'Foto profil berhasil dihapus.',
            'data' => [
                'user' => [
                    'id_user' => $user->id_user,
                    'username' => $user->username,
                    'foto_profil_url' => $user->foto_profil_url,
                ],
            ],
        ]);
    }

}