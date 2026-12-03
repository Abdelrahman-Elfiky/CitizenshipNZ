import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';

/// Only the file path is kept in preferences; the picture itself is a small file in the app's private storage.
const avatarStoreKey = 'cnz.avatar.v1';

const _channel = MethodChannel('nz.citizenship/avatar');

/// Choosing a picture is implemented natively on Android and iOS (no extra package or permission).
bool get avatarSupported => defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

/// The profile picture's path, or null for the default avatar.
class AvatarNotifier extends Notifier<String?> {
  @override
  String? build() {
    final path = ref.read(sharedPrefsProvider).getString(avatarStoreKey);
    // A missing file (for example after a restore to another phone) falls back to the default avatar.
    if (path == null) return null;
    if (File(path).existsSync()) return path;
    // iOS moves the app's folder between updates: ask the native side where the same file is now.
    if (defaultTargetPlatform == TargetPlatform.iOS) Future.microtask(() => _relocate(path));
    return null;
  }

  Future<void> _relocate(String old) async {
    try {
      final now = await _channel.invokeMethod<String>('resolve', old.split('/').last);
      if (now == null) return;
      await ref.read(sharedPrefsProvider).setString(avatarStoreKey, now);
      state = now;
    } on PlatformException {
      // keep the default avatar
    } on MissingPluginException {
      // no native side
    }
  }

  /// Opens the system picker. Returns an error message, or null on success or cancel (nothing changes on cancel).
  Future<String?> pick() async {
    try {
      final path = await _channel.invokeMethod<String>('pick');
      if (path == null) return null;
      await ref.read(sharedPrefsProvider).setString(avatarStoreKey, path);
      state = path;
      await _prune(path.split('/').last); // the replaced picture is no longer referenced
      return null;
    } on PlatformException catch (e) {
      if (e.code == 'busy') return null;
      if (e.code == 'unsupported') return 'Choosing a photo needs a newer version of iOS.';
      return "We couldn't open that photo. Please try another one.";
    } on MissingPluginException {
      return 'Choosing a photo is not available on this device.';
    }
  }

  Future<void> remove() async {
    await ref.read(sharedPrefsProvider).remove(avatarStoreKey);
    state = null;
    await _prune(null);
  }

  Future<void> _prune(String? keep) async {
    try {
      await _channel.invokeMethod<void>('prune', keep);
    } on PlatformException {
      // an old copy is left behind; nothing the person needs to know
    } on MissingPluginException {
      // no native side (tests, other platforms)
    }
  }
}

final avatarProvider = NotifierProvider<AvatarNotifier, String?>(AvatarNotifier.new);
