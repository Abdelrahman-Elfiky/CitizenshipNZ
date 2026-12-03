import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/dialogs.dart';
import '../services/avatar_state.dart';

/// The optional profile picture; without one, the first initial (or a person icon) on navy.
class ProfileAvatar extends ConsumerWidget {
  const ProfileAvatar({super.key, required this.name});
  final String name;

  static const _size = 68.0;

  Future<void> _choose(BuildContext context, WidgetRef ref) async {
    final error = await ref.read(avatarProvider.notifier).pick();
    if (error != null && context.mounted) showToast(context, error);
  }

  Future<void> _menu(BuildContext context, WidgetRef ref) async {
    if (ref.read(avatarProvider) == null) return _choose(context, ref);
    final action = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AppButton(label: 'Choose another photo', onPressed: () => Navigator.pop(ctx, 'choose')),
          const SizedBox(height: 8),
          AppButton(label: 'Remove photo', kind: ButtonKind.danger, onPressed: () => Navigator.pop(ctx, 'remove')),
        ]),
      ),
    );
    if (!context.mounted) return;
    if (action == 'choose') await _choose(context, ref);
    if (action == 'remove') await ref.read(avatarProvider.notifier).remove();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = ref.watch(avatarProvider);
    final fallback = name.isEmpty
        ? const Icon(Icons.person_outline_rounded, color: Colors.white, size: 30)
        : Text(name.characters.first.toUpperCase(), style: AppText.h2.copyWith(color: Colors.white, fontWeight: FontWeight.w800));
    final circle = Container(
      width: _size,
      height: _size,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(color: AppColors.nav, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: path == null
          ? fallback
          : Image.file(
              File(path),
              width: _size,
              height: _size,
              fit: BoxFit.cover,
              cacheWidth: (_size * MediaQuery.devicePixelRatioOf(context)).round(),
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => fallback,
            ),
    );
    if (!avatarSupported) return circle;
    return Semantics(
      container: true,
      button: true,
      label: path == null ? 'Add a profile photo (optional)' : 'Change or remove your profile photo',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _menu(context, ref),
        child: ExcludeSemantics(
          child: Stack(clipBehavior: Clip.none, children: [
            circle,
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(color: AppColors.brand, shape: BoxShape.circle, border: Border.all(color: AppColors.pageBg, width: 2)),
                child: const Icon(Icons.photo_camera_outlined, size: 14, color: Colors.white),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
