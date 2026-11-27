import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/content.dart';
import 'services/content_repository.dart';

/// Overridden in main() with the initialised instance.
final sharedPrefsProvider = Provider<SharedPreferences>(
    (ref) => throw UnimplementedError('sharedPrefsProvider not overridden'));

final contentRepositoryProvider =
    Provider<ContentRepository>((ref) => const ContentRepository());

/// All bundled content, loaded once while the splash animation plays.
final contentProvider = FutureProvider<AppContent>(
    (ref) => ref.read(contentRepositoryProvider).load());
