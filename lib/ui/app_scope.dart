import 'package:flutter/widgets.dart';

import '../data/register_store.dart';

/// Makes the one [RegisterStore] available to every screen and rebuilds them
/// when the register changes.
class RegisterScope extends InheritedNotifier<RegisterStore> {
  const RegisterScope({
    required RegisterStore super.notifier,
    required super.child,
    super.key,
  });

  static RegisterStore of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<RegisterScope>();
    assert(scope?.notifier != null, 'No RegisterScope found in context');
    return scope!.notifier!;
  }
}
