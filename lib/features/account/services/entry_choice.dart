import 'package:shared_preferences/shared_preferences.dart';

/// How the person chose to enter the app. Only the choice is stored: it is not an account and holds no credentials.
const entryChoiceStoreKey = 'cnz.account.entry.v1';

/// Records that existed before the welcome screen did. Anyone who has one is an existing user (finished or part-way
/// through setup) and is never interrupted by it.
const _existingDataKeys = ['cnz.profile.v1', 'cnz.calculator.v1', 'cnz.entries.v1', 'cnz.checklist.v1'];

/// True only on a first launch where no mode has been chosen.
bool needsAccountWelcome(SharedPreferences prefs) =>
    prefs.getString(entryChoiceStoreKey) == null && !_existingDataKeys.any(prefs.containsKey);

/// Remembers the choice. 'guest', or 'account' once a real server has signed the person in.
Future<void> saveEntryChoice(SharedPreferences prefs, String choice) => prefs.setString(entryChoiceStoreKey, choice);
