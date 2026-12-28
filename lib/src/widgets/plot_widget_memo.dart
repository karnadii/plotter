// Per-slot widget memoisation for [Plot]'s chrome overlays.
//
// Part of 'plot.dart'. A viewport change rebuilds the plot's overlay stack
// every frame, but most overlays (control dock, legend, pinch readout) only
// depend on a handful of coarse inputs. Returning the *identical* widget
// instance while those inputs are unchanged lets the framework skip the
// whole subtree (`Element.updateChild` short-circuits on identical widgets),
// which removes ~100 element rebuilds per pan/zoom frame.
part of 'plot.dart';

/// Caches one built [Widget] and returns it unchanged while [resolve] is
/// called with an equal dependency list.
///
/// Dependencies compare by identity first, then `==`; `List` dependencies
/// compare element-wise so a host that rebuilds an equal series list every
/// tick still hits the cache.
class _WidgetMemo {
  List<Object?>? _deps;
  Widget? _widget;

  /// Returns the cached widget when [deps] equals the previous call's list,
  /// otherwise rebuilds it with [build] and caches the result.
  Widget resolve(List<Object?> deps, Widget Function() build) {
    final previous = _deps;
    if (previous != null && _sameDeps(previous, deps)) return _widget!;
    _deps = deps;
    return _widget = build();
  }

  static bool _sameDeps(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i];
      final y = b[i];
      if (identical(x, y)) continue;
      if (x is List && y is List) {
        if (!listEquals(x, y)) return false;
        continue;
      }
      if (x != y) return false;
    }
    return true;
  }
}

/// Memoises `config.copyWith(selectedSeries: ...)`.
///
/// The paint layers re-derive a selection-bearing config on every rebuild.
/// A fresh instance defeats `identical` short-circuits in
/// `shouldRepaint` (forcing a deep Equatable walk of the whole style tree)
/// and discards the instance's palette cache. Reusing the previous result
/// while both inputs are identical avoids both.
class _SelectionConfigCache {
  ResolvedConfig? _base;
  List<PlotSeries>? _selection;
  ResolvedConfig? _result;

  /// Returns [base] with [selection] applied, reusing the last result when
  /// neither input changed (by identity).
  ResolvedConfig resolve(ResolvedConfig base, List<PlotSeries> selection) {
    final cached = _result;
    if (cached != null &&
        identical(_base, base) &&
        identical(_selection, selection)) {
      return cached;
    }
    _base = base;
    _selection = selection;
    return _result = base.copyWith(selectedSeries: selection);
  }
}
