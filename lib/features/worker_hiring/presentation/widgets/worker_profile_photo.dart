import 'package:flutter/material.dart';

/// Safe public worker photo with a neutral placeholder and broken-image
/// fallback.
class WorkerProfilePhoto extends StatelessWidget {
  const WorkerProfilePhoto({super.key, required this.photoUrl, this.size = 72});

  final String? photoUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final bool hasPhoto = photoUrl != null && photoUrl!.trim().isNotEmpty;
    final Widget placeholder = Icon(
      Icons.person_outline,
      size: size * 0.55,
      color: colors.onSurfaceVariant,
    );

    return Semantics(
      image: true,
      label: hasPhoto ? 'Worker profile photo' : 'No worker profile photo',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.18),
        child: Container(
          width: size,
          height: size,
          color: colors.surfaceContainerHighest,
          child: hasPhoto
              ? Image.network(
                  photoUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Center(child: placeholder),
                )
              : Center(child: placeholder),
        ),
      ),
    );
  }
}
