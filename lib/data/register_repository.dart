import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/register.dart';

/// The result of trying to open the saved register.
class LoadResult {
  const LoadResult.fresh()
      : register = null,
        damaged = false,
        message = null;
  const LoadResult.loaded(this.register)
      : damaged = false,
        message = null;
  const LoadResult.damaged(this.message)
      : register = null,
        damaged = true;

  /// The register when it opened cleanly, else `null`.
  final Register? register;

  /// True when a file exists but could not be read. The caller must NOT treat
  /// this as an empty site: the data is still on the device, just unreadable.
  final bool damaged;
  final String? message;
}

/// Reads and writes the whole register to the device's own storage, as one
/// JSON document under one key. No server, no sync, no socket.
class RegisterRepository {
  RegisterRepository(SharedPreferences prefs) : _prefs = prefs;

  /// For a device that will not give the app storage. The app still runs and
  /// still adds up; it just cannot keep anything, and says so.
  RegisterRepository.unavailable() : _prefs = null;

  static const String storageKey = 'toolboxlog.register.v1';

  final SharedPreferences? _prefs;

  bool get isPersistent => _prefs != null;

  /// Opens the stored register. A missing file is a genuinely new register; an
  /// unreadable one is reported as damaged so the app can refuse to overwrite
  /// it and tell the user what to do.
  LoadResult load() {
    final raw = _prefs?.getString(storageKey);
    if (raw == null || raw.isEmpty) return const LoadResult.fresh();
    try {
      return LoadResult.loaded(Register.fromJson(jsonDecode(raw)));
    } on FormatException catch (e) {
      return LoadResult.damaged(
          'The saved register could not be read (${e.message}). Your data has '
          'not been changed. Copy the file out before starting over.');
    }
  }

  /// Writes the register. Returns false if the platform refused to store it,
  /// so the store can warn instead of pretending the entry is safe.
  Future<bool> save(Register register) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    return prefs.setString(storageKey, jsonEncode(register.toJson()));
  }

  Future<bool> clear() async => await _prefs?.remove(storageKey) ?? true;
}
