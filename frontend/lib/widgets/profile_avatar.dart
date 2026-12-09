import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Avatar bulat: menampilkan foto profil dari server jika ada,
/// kalau tidak ada (atau gagal dimuat) tampil ikon orang.
class ProfileAvatar extends StatelessWidget {
  final String? photoUrl;
  final double size;
  final double iconSize;
  final bool outlined; // gaya kecil di Beranda (latar terang + garis tepi)
  final bool shadow;

  const ProfileAvatar({
    super.key,
    required this.photoUrl,
    required this.size,
    required this.iconSize,
    this.outlined = false,
    this.shadow = true,
  });

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      Icons.person,
      size: iconSize,
      color: outlined ? AppColors.primary : Colors.white,
    );
    final url = photoUrl;

    return Semantics(
      label: 'Foto profil',
      image: true,
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: outlined ? AppColors.primaryLight : AppColors.primary,
          shape: BoxShape.circle,
          border:
              outlined ? Border.all(color: AppColors.primary, width: 1.5) : null,
          boxShadow: shadow && !outlined
              ? [
                  BoxShadow(
                    color: AppColors.primary.withAlpha(50),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: (url != null && url.isNotEmpty)
            ? Image.network(
                url,
                width: size,
                height: size,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, progress) =>
                    progress == null ? child : icon,
                errorBuilder: (context, error, stackTrace) => icon,
              )
            : icon,
      ),
    );
  }
}