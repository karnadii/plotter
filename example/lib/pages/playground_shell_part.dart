part of 'playground_page.dart';

extension _PlaygroundShellExt on _PlaygroundPageState {
  ThemeData _resolveTheme(ThemeData inherited) {
    switch (_themeMode) {
      case ThemeMode.light:
        return ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.blue,
            brightness: Brightness.light,
          ),
        );
      case ThemeMode.dark:
        return ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.blue,
            brightness: Brightness.dark,
          ),
        );
      case ThemeMode.system:
        return inherited;
    }
  }

  IconData _themeIcon(ThemeMode mode) => switch (mode) {
    ThemeMode.light => Icons.light_mode,
    ThemeMode.dark => Icons.dark_mode,
    ThemeMode.system => Icons.brightness_auto,
  };

  String _themeTooltip(ThemeMode mode) => switch (mode) {
    ThemeMode.light => 'Theme: Light (click for Dark)',
    ThemeMode.dark => 'Theme: Dark (click for System)',
    ThemeMode.system => 'Theme: System (click for Light)',
  };
  Widget _buildContent(ThemeData theme) {
    final series = _buildSeries();
    final wide = MediaQuery.sizeOf(context).width > 960;
    void toggle(_Panel panel) {
      _setState(() {
        if (!wide) {
          _compactPanel = _compactPanel == panel ? null : panel;
        } else if (panel == _Panel.equations) {
          _showLeftPanel = !_showLeftPanel;
        } else {
          _showRightPanel = !_showRightPanel;
        }
      });
    }

    final showLeft = wide ? _showLeftPanel : _compactPanel == _Panel.equations;
    final showRight = wide ? _showRightPanel : _compactPanel == _Panel.settings;

    return Scaffold(
      appBar: AppBar(
        title: Text(wide ? 'Interactive Playground' : 'Playground'),
        actions: [
          IconButton(
            icon: Icon(_themeIcon(_themeMode)),
            tooltip: _themeTooltip(_themeMode),
            onPressed: () => _setState(() {
              _themeMode = switch (_themeMode) {
                ThemeMode.system => ThemeMode.light,
                ThemeMode.light => ThemeMode.dark,
                ThemeMode.dark => ThemeMode.system,
              };
            }),
          ),
          IconButton(
            icon: Icon(showLeft ? Icons.format_list_bulleted : Icons.functions),
            tooltip: 'Toggle Expressions Panel',
            onPressed: () => toggle(_Panel.equations),
          ),
          IconButton(
            icon: Icon(showRight ? Icons.settings : Icons.settings_outlined),
            tooltip: 'Toggle Options Panel',
            onPressed: () => toggle(_Panel.settings),
          ),
          IconButton(
            icon: const Icon(Icons.download),
            tooltip: 'Export PNG',
            onPressed: _exportPng,
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (wide && showLeft)
                SizedBox(width: 300, child: _buildLeftPane(theme)),
              Expanded(
                child: Plot(
                  spec: PlotSpec(series: series),
                  viewport: _autoFit
                      ? ViewportSpec(lockAspectRatio: _lockAspectRatio)
                      : ViewportSpec(
                          xMin: _xMin,
                          xMax: _xMax,
                          yMin: _yMin,
                          yMax: _yMax,
                          lockAspectRatio: _lockAspectRatio,
                        ),
                  theme: theme.brightness == Brightness.dark
                      ? PlotTheme.dark()
                      : PlotTheme.light(),
                  grid: !_showGrid
                      ? PlotGrid.none
                      : switch (_gridType) {
                          _PlaygroundGridKind.cartesian => CartesianGrid(
                            showMinor: _showMinorGrid,
                            minorSubdivisions: _showSubMinorGrid ? 4 : null,
                            minorLineWidth: _showSubMinorGrid ? 0.45 : 0.3,
                            showSubMinor: _showSubMinorGrid,
                            subMinorLineWidth: _showSubMinorGrid ? 0.22 : 0.2,
                            lineStyle: _gridLineStyle,
                          ),
                          _PlaygroundGridKind.polar => PolarGrid(
                            showMinor: _showMinorGrid,
                            minorSubdivisions: _showSubMinorGrid ? 4 : null,
                            minorLineWidth: _showSubMinorGrid ? 0.45 : 0.3,
                            showSubMinor: _showSubMinorGrid,
                            subMinorLineWidth: _showSubMinorGrid ? 0.22 : 0.2,
                            radialLineCount: _polarRadialLineCount,
                            showRadiusLabels: _showPolarRadiusLabels,
                            lineStyle: _gridLineStyle,
                          ),
                          _PlaygroundGridKind.dots => DotGrid(
                            dotRadius: _gridDotRadius,
                          ),
                          _PlaygroundGridKind.isometric => IsometricGrid(
                            showMinor: _showMinorGrid,
                            minorSubdivisions: _showSubMinorGrid ? 4 : null,
                            minorLineWidth: _showSubMinorGrid ? 0.45 : 0.3,
                            lineStyle: _gridLineStyle,
                            spacing: _isometricMajorSpacing > 0
                                ? _isometricMajorSpacing
                                : null,
                            angle: _isometricAngleDegrees * math.pi / 180.0,
                          ),
                        },
                  xAxis: AxisStyle(
                    title: _xLabel,
                    step: _xStep,
                    showSpine: _showXAxis,
                    showTickLabels: _showXTickLabels,
                    usePiLabels: _useXPiLabels,
                    arrows: _xArrows,
                    lineStyle: _xAxisLineStyle,
                    spineExtent: _xSpineExtent,
                    arrowHead: _xArrowHead,
                    showMinorTicks: _xShowMinorTicks,
                    titleStyle: TextStyle(fontSize: _xAxisLabelFontSize),
                    tickLabelStyle: TextStyle(fontSize: _xAxisTickFontSize),
                  ),
                  yAxis: AxisStyle(
                    title: _yLabel,
                    step: _yStep,
                    showSpine: _showYAxis,
                    showTickLabels: _showYTickLabels,
                    usePiLabels: _useYPiLabels,
                    arrows: _yArrows,
                    lineStyle: _yAxisLineStyle,
                    spineExtent: _ySpineExtent,
                    arrowHead: _yArrowHead,
                    showMinorTicks: _yShowMinorTicks,
                    titleStyle: TextStyle(fontSize: _yAxisLabelFontSize),
                    tickLabelStyle: TextStyle(fontSize: _yAxisTickFontSize),
                  ),
                  rightYAxis: _showRightAxis
                      ? SecondaryAxisSpec(
                          yMin: _rightYMin,
                          yMax: _rightYMax,
                          style: AxisStyle(
                            title: _rightYLabel.isEmpty ? null : _rightYLabel,
                            showTickLabels: _showRightAxisLabels,
                            lineStyle: _rightYAxisLineStyle,
                          ),
                        )
                      : null,
                  interaction: PlotInteraction(
                    enablePan: _enablePan,
                    enableZoom: _enableZoom,
                    enableZoomToRect: _enableZoomToRect,
                    enableKeyboard: _enableKeyboard,
                    enableCrosshair: _enableCrosshair,
                    enableSnapToCurve: _enableSnapToCurve,
                    enableSnapToGrid: _enableSnapToGrid,
                    enableScrollZoom: _enableScrollZoom,
                    showZoomControls: _showZoomControls,
                    showFullscreenButton: _showFullscreenButton,
                    showHelpButton: _showHelpButton,
                    showTangentOnSnap: _showTangentOnSnap,
                    deferSeriesUpdateDuringPan: _deferSeriesUpdateDuringPan,
                    autofocus: _autofocus,
                    unboundedPan: _unboundedPan,
                    unboundedZoom: _unboundedZoom,
                    minZoom: _minZoom,
                    maxZoom: _maxZoom,
                    poiVisibility: _enableInterestPoints
                        ? PoiVisibility.always
                        : PoiVisibility.onSelected,
                  ),
                  scale: ScaleSpec(
                    xScale: _xScale,
                    yScale: _yScale,
                    xAxisType: _xAxisType,
                    yAxisType: _yAxisType,
                    angleUnit: _angleUnit,
                  ),
                  annotations: _annotations
                      .map((item) => item.toAnnotation())
                      .toList(),
                  draggablePoints: _draggablePoints
                      .map((item) => item.toDraggablePoint())
                      .toList(),
                  controller: _controller,
                ),
              ),
              if (wide && showRight)
                SizedBox(width: 320, child: _buildRightPane(theme)),
            ],
          ),
          if (!wide && _compactPanel != null)
            Material(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: showLeft
                        ? _buildLeftPane(theme)
                        : _buildRightPane(theme),
                  ),
                  SafeArea(
                    top: false,
                    minimum: const EdgeInsets.all(8),
                    child: FilledButton.icon(
                      onPressed: () => _setState(() => _compactPanel = null),
                      icon: const Icon(Icons.show_chart),
                      label: const Text('View graph'),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLeftPane(ThemeData theme) {
    return Container(
      color: theme.colorScheme.surfaceContainerLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              'Equations',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _expressionItems.length,
              itemBuilder: (context, index) {
                final item = _expressionItems[index];
                final color = Colors.primaries[index % Colors.primaries.length];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12.0),
                  child: Row(
                    children: [
                      Container(
                        width: 12,
                        height: 48,
                        decoration: BoxDecoration(
                          color: item.isVisible
                              ? color
                              : theme.colorScheme.outlineVariant,
                          borderRadius: BorderRadius.circular(6),
                          boxShadow: item.isVisible
                              ? [
                                  BoxShadow(
                                    color: color.withValues(alpha: 0.3),
                                    blurRadius: 4,
                                    offset: const Offset(2, 2),
                                  ),
                                ]
                              : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: item.controller,
                          decoration: InputDecoration(
                            hintText: 'e.g. sin(x)',
                            labelText: 'y = f(x)',
                            isDense: true,
                            filled: true,
                            fillColor: theme.colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.3),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: theme.colorScheme.primary,
                                width: 2,
                              ),
                            ),
                          ),
                          onChanged: (_) => _setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        icon: Icon(
                          item.isVisible
                              ? Icons.visibility
                              : Icons.visibility_off,
                        ),
                        color: item.isVisible
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outline,
                        onPressed: () {
                          _setState(() {
                            item.isVisible = !item.isVisible;
                          });
                        },
                      ),
                      if (_expressionItems.length > 1) ...[
                        IconButton(
                          icon: const Icon(Icons.delete_outline),
                          color: theme.colorScheme.error,
                          onPressed: () {
                            _setState(() {
                              item.dispose();
                              _expressionItems.removeAt(index);
                            });
                          },
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: FilledButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Add Expression'),
              onPressed: () {
                _setState(() {
                  _expressionItems.add(_ExpressionItem());
                });
              },
            ),
          ),
        ],
      ),
    );
  }
}
