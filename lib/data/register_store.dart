import 'package:flutter/foundation.dart';

import '../domain/incident_rules.dart';
import '../domain/register.dart';
import 'register_repository.dart';

/// Holds the one register the app is showing and writes every change straight
/// to the device. All arithmetic lives in the domain; this class only decides
/// *when* to save, hands out new ids, and refuses to write over a damaged file.
class RegisterStore extends ChangeNotifier {
  RegisterStore(this._repository) {
    final result = _repository.load();
    _damagedMessage = result.message;
    _register = result.register ?? Register();
  }

  final RegisterRepository _repository;

  late Register _register;
  Register get register => _register;

  String? _damagedMessage;

  /// Non-null when the saved file could not be read. While set, no append is
  /// allowed, so the app cannot overwrite data it failed to understand.
  String? get damagedMessage => _damagedMessage;
  bool get isDamaged => _damagedMessage != null;

  bool get isPersistent => _repository.isPersistent;

  String? _saveError;
  String? get saveError => _saveError;

  int _sequence = 0;
  String newWorkerId() {
    _sequence++;
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    return 'w-$stamp-$_sequence';
  }

  Future<void> _commit(Register next) async {
    _register = next;
    notifyListeners();
    final ok = await _repository.save(next);
    final error = ok ? null : 'This device would not store the last change.';
    if (error != _saveError) {
      _saveError = error;
      notifyListeners();
    }
  }

  /// Appends one event. Does nothing while the register is damaged.
  Future<void> add(PendingEvent event) async {
    if (isDamaged) return;
    await _commit(_register.append(event, DateTime.now()));
  }

  Future<void> setProjectName(String name) =>
      _commit(_register.copyWith(projectName: name.trim()));

  Future<void> setJurisdiction(Jurisdiction j) =>
      _commit(_register.copyWith(jurisdiction: j));

  Future<void> setRule(Jurisdiction j, IncidentCategory c, DeadlineRule rule) =>
      _commit(
        _register.copyWith(params: _register.params.withRule(j, c, rule)),
      );

  /// Discards the unreadable file and starts a new register. The only way out
  /// of the damaged state, and it is destructive, so the UI confirms first.
  Future<void> startFresh() async {
    await _repository.clear();
    _register = Register();
    _damagedMessage = null;
    _saveError = null;
    notifyListeners();
  }
}
