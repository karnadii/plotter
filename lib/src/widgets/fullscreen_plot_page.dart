// Fullscreen route for Plot. Part of the plot.dart library so the route can
// mirror the parent widget and read the inner plot's live viewport.
part of 'plot.dart';

/// What the page and the fullscreen plot tell each other about the view.
typedef _ViewState = ({
  ViewPosition view,
  vp.ViewportSpec home,
  bool isHomeStale,
  bool needsFit,
});

/// Tells the [Plot] inside a fullscreen route that it is one, and where to
/// start.
class _FullscreenPlotScope extends InheritedWidget {
  const _FullscreenPlotScope({
    required this.plotKey,
    required this.view,
    required super.child,
  });

  /// The key of the plot that fills the route. Another plot inside it, for
  /// instance in an overlay, is not the fullscreen one.
  final Key plotKey;

  final _ViewState view;

  /// The scope of [plot], or null when it is a plot on a page.
  static _FullscreenPlotScope? of(BuildContext context, Plot plot) {
    final scope = context.getInheritedWidgetOfExactType<_FullscreenPlotScope>();
    return scope?.plotKey == plot.key ? scope : null;
  }

  @override
  bool updateShouldNotify(covariant _FullscreenPlotScope oldWidget) => false;
}

/// Modal route body that renders the parent [Plot] in fullscreen.
///
/// Pushed by the control dock's fullscreen button (or
/// [PlotController.toggleFullscreen]). It does not snapshot settings: it
/// rebuilds from [source], which the parent plot updates on every
/// `didUpdateWidget`, so every parameter (renderers, engine, builders,
/// annotations) and every later change (slider values, dragged points) reaches
/// the fullscreen plot. On pop it returns the view of the inner plot, so that
/// the parent goes there, with or without a controller.
class _FullscreenPlotPage extends StatefulWidget {
  const _FullscreenPlotPage({
    required this.source,
    required this.resolveSampler,
    required this.view,
    required this.localizations,
    required this.textDirection,
  });

  /// The parent [Plot], kept current by the parent state.
  final ValueListenable<Plot> source;

  /// The parent's resolved sampler, reused so curve caches stay warm.
  final PlotSampler Function() resolveSampler;

  /// The parent's view when fullscreen was entered.
  final _ViewState view;

  /// The texts of the parent.
  final PlotLocalizations localizations;

  /// The direction of the page around the parent.
  final TextDirection textDirection;

  @override
  State<_FullscreenPlotPage> createState() => _FullscreenPlotPageState();
}

class _FullscreenPlotPageState extends State<_FullscreenPlotPage> {
  final GlobalKey<_PlotState> _innerKey = GlobalKey<_PlotState>();

  /// Whether the parent had another language or direction than the app. If not,
  /// this page follows the app when that changes.
  bool? _hasOwnWords;
  bool? _hasOwnDirection;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _hasOwnWords ??= PlotLocalizations.of(context) != widget.localizations;
    _hasOwnDirection ??= Directionality.of(context) != widget.textDirection;
  }

  @override
  void initState() {
    super.initState();
    // The plot is all there is on this page, so the keys go to it.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _innerKey.currentState?.requestKeyboardFocus(),
    );
  }

  _ViewState get _liveView => _innerKey.currentState?._viewState ?? widget.view;

  /// [child] in the language and direction of the parent.
  Widget _inParentLanguage(BuildContext context, Widget child) {
    // The direction goes inside, because a language brings its own.
    final directed = Directionality(
      textDirection: _hasOwnDirection ?? false
          ? widget.textDirection
          : Directionality.of(context),
      child: child,
    );
    if (!(_hasOwnWords ?? false)) return directed;
    return Localizations.override(
      context: context,
      delegates: [_ParentWords(widget.localizations)],
      child: directed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) Navigator.of(context).pop(_liveView);
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: SafeArea(
          child: _inParentLanguage(
            context,
            _FullscreenPlotScope(
              plotKey: _innerKey,
              view: widget.view,
              child: ValueListenableBuilder<Plot>(
                valueListenable: widget.source,
                builder: (context, parent, _) => parent._fullscreenCopy(
                  key: _innerKey,
                  sampler: widget.resolveSampler(),
                  initialPanZoom: widget.view.view.panZoom,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Gives the texts of the parent to every language.
class _ParentWords extends LocalizationsDelegate<PlotLocalizations> {
  const _ParentWords(this.words);

  final PlotLocalizations words;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<PlotLocalizations> load(Locale locale) => SynchronousFuture(words);

  @override
  bool shouldReload(_ParentWords old) => words != old.words;
}
