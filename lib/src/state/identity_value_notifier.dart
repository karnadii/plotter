import 'package:flutter/foundation.dart';

/// A [ValueNotifier] that notifies on IDENTITY changes rather than
/// structural-equality changes.
///
/// [ValueNotifier]'s setter skips its notification when the new value
/// compares `==` to the old one. Series types are Equatable, so moving a
/// selection between two STRUCTURALLY equal series (distinct instances)
/// would be a silent no-op: listeners never fire, and plotter's highlight
/// tween / selection pill never follow. This notifier compares with
/// [identical], so an equal-but-distinct instance still produces exactly
/// ONE notification — no null-bridging required.
class IdentityValueNotifier<T> extends ValueNotifier<T> {
  /// Creates a notifier holding [initialValue].
  ///
  /// The superclass storage is initialized too but stays dead: both the
  /// getter and the setter below are overridden to use this class's own
  /// field, because the superclass's private value cell can only be
  /// written through its `==`-gated setter.
  IdentityValueNotifier(this._value) : super(_value);

  T _value;

  @override
  T get value => _value;

  @override
  set value(T newValue) {
    if (identical(_value, newValue)) return;
    _value = newValue;
    notifyListeners();
  }
}
