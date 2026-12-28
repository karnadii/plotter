import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';

/// A single entry inside the plot's control dock.
///
/// Pass a list of [PlotDockItem]s to `Plot.dockItems` to fully
/// replace the default dock contents. When `dockItems` is `null`
/// (the default), the dock renders the built-in zoom/fullscreen/
/// help items gated by `PlotInteraction` flags.
///
/// Construct a button via [PlotDockItem.new] ([PlotDockButton]) or insert a
/// separator via [PlotDockItem.divider] ([PlotDockDivider]).
sealed class PlotDockItem extends Equatable {
  const PlotDockItem._();

  /// Creates a tappable dock button with [icon], [onPressed], and [tooltip].
  /// Pass `enabled: false` for a dimmed, non-interactive button.
  const factory PlotDockItem({
    required IconData icon,
    required VoidCallback onPressed,
    required String tooltip,
    String? shortcut,
    bool enabled,
  }) = PlotDockButton;

  /// Visual separator rendered between button groups.
  const factory PlotDockItem.divider() = PlotDockDivider;

  /// `true` if this item is a [PlotDockDivider] rather than a [PlotDockButton].
  bool get isDivider => this is PlotDockDivider;
}

/// A tappable button entry inside the plot's control dock.
final class PlotDockButton extends PlotDockItem {
  /// Icon shown inside the dock button.
  final IconData icon;

  /// Called when the user taps the button.
  final VoidCallback onPressed;

  /// Whether the button is currently interactive. Disabled buttons render
  /// dimmed and ignore taps.
  final bool enabled;

  /// What the button does, for the tooltip and for a screen reader. An empty
  /// string leaves both out.
  final String tooltip;

  /// The key that does the same, such as `R`. The tooltip shows it.
  final String? shortcut;

  /// Creates a tappable dock button with [icon], [onPressed], and [tooltip].
  const PlotDockButton({
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.shortcut,
    this.enabled = true,
  }) : super._();

  @override
  List<Object?> get props => [icon, onPressed, enabled, tooltip, shortcut];
}

/// A visual separator rendered between button groups in the control dock.
final class PlotDockDivider extends PlotDockItem {
  /// Creates a dock divider entry.
  const PlotDockDivider() : super._();

  @override
  List<Object?> get props => const [];
}
