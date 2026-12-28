part of 'playground_page.dart';

extension _PlaygroundSettingsExt on _PlaygroundPageState {
  Widget _buildRightPane(ThemeData theme) {
    return Container(
      color: theme.colorScheme.surfaceContainerLow,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Settings',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          _buildViewportSettings(theme),
          const SizedBox(height: 16),
          _buildGridSettings(theme),
          const SizedBox(height: 16),
          _buildAxisSettings(theme),
          const SizedBox(height: 16),
          _buildRightAxisSettings(theme),
          const SizedBox(height: 16),
          _buildScaleSettings(theme),
          const SizedBox(height: 16),
          _buildInteractionSettings(theme),
          const SizedBox(height: 16),
          _buildAnnotationsSettings(theme),
          const SizedBox(height: 16),
          _buildDraggablePointsSettings(theme),
        ],
      ),
    );
  }

  Widget _buildCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ExpansionTile(
        initiallyExpanded: true,
        leading: Icon(icon),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        childrenPadding: const EdgeInsets.all(16),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _buildViewportSettings(ThemeData theme) {
    return _buildCard(
      title: 'Viewport Bounds',
      icon: Icons.zoom_out_map,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(labelText: 'xMin'),
                keyboardType: TextInputType.number,
                controller: _xMinCtrl,
                onSubmitted: (val) =>
                    _setState(() => _xMin = double.tryParse(val) ?? _xMin),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                decoration: const InputDecoration(labelText: 'xMax'),
                keyboardType: TextInputType.number,
                controller: _xMaxCtrl,
                onSubmitted: (val) =>
                    _setState(() => _xMax = double.tryParse(val) ?? _xMax),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(labelText: 'yMin'),
                keyboardType: TextInputType.number,
                controller: _yMinCtrl,
                onSubmitted: (val) =>
                    _setState(() => _yMin = double.tryParse(val) ?? _yMin),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                decoration: const InputDecoration(labelText: 'yMax'),
                keyboardType: TextInputType.number,
                controller: _yMaxCtrl,
                onSubmitted: (val) =>
                    _setState(() => _yMax = double.tryParse(val) ?? _yMax),
              ),
            ),
          ],
        ),
        SwitchListTile(
          title: const Text('Lock Aspect Ratio'),
          value: _lockAspectRatio,
          onChanged: (val) => _setState(() => _lockAspectRatio = val),
        ),
        SwitchListTile(
          title: const Text('Auto-fit on series change'),
          value: _autoFit,
          onChanged: (val) => _setState(() => _autoFit = val),
        ),
        const SizedBox(height: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.center_focus_strong),
              label: const Text('Fit to Data'),
              onPressed: () => _controller.fitToData(),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.refresh),
              label: const Text('Reset Viewport'),
              onPressed: () => _controller.resetViewport(),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildGridSettings(ThemeData theme) {
    return _buildCard(
      title: 'Grid Configuration',
      icon: Icons.grid_on,
      children: [
        SwitchListTile(
          title: const Text('Show Grid'),
          value: _showGrid,
          onChanged: (val) => _setState(() => _showGrid = val),
        ),
        DropdownButtonFormField<_PlaygroundGridKind>(
          initialValue: _gridType,
          decoration: const InputDecoration(labelText: 'Grid Type'),
          items: _PlaygroundGridKind.values
              .map((t) => DropdownMenuItem(value: t, child: Text(t.name)))
              .toList(),
          onChanged: (val) => _setState(() {
            if (val != null) _gridType = val;
          }),
        ),
        if (_gridType == _PlaygroundGridKind.cartesian ||
            _gridType == _PlaygroundGridKind.polar ||
            _gridType == _PlaygroundGridKind.isometric) ...[
          SwitchListTile(
            title: const Text('Minor Grid'),
            value: _showMinorGrid,
            onChanged: (val) => _setState(() => _showMinorGrid = val),
          ),
          if (_gridType != _PlaygroundGridKind.isometric)
            SwitchListTile(
              title: const Text('Sub-Minor Grid'),
              value: _showSubMinorGrid,
              onChanged: (val) => _setState(() => _showSubMinorGrid = val),
            ),
          DropdownButtonFormField<PlotLineStyle>(
            initialValue: _gridLineStyle,
            decoration: const InputDecoration(labelText: 'Grid Line Style'),
            items: PlotLineStyle.values
                .map((s) => DropdownMenuItem(value: s, child: Text(s.name)))
                .toList(),
            onChanged: (val) => _setState(() {
              if (val != null) _gridLineStyle = val;
            }),
          ),
        ],
        if (_gridType == _PlaygroundGridKind.dots) ...[
          const SizedBox(height: 8),
          const Text('Dot Radius'),
          Slider(
            value: _gridDotRadius,
            min: 0.5,
            max: 5.0,
            divisions: 9,
            label: _gridDotRadius.toStringAsFixed(1),
            onChanged: (val) => _setState(() => _gridDotRadius = val),
          ),
        ],
        if (_gridType == _PlaygroundGridKind.isometric) ...[
          const SizedBox(height: 8),
          const Text('Isometric Spacing'),
          Slider(
            value: _isometricMajorSpacing,
            min: 0.0,
            max: 5.0,
            divisions: 10,
            label: _isometricMajorSpacing == 0.0
                ? 'Auto'
                : _isometricMajorSpacing.toStringAsFixed(1),
            onChanged: (val) => _setState(() => _isometricMajorSpacing = val),
          ),
          const SizedBox(height: 8),
          const Text('Isometric Angle'),
          Slider(
            value: _isometricAngleDegrees,
            min: 0.0,
            max: 60.0,
            divisions: 12,
            label: '${_isometricAngleDegrees.round()}°',
            onChanged: (val) => _setState(() => _isometricAngleDegrees = val),
          ),
        ],
        if (_gridType == _PlaygroundGridKind.polar) ...[
          const SizedBox(height: 8),
          const Text('Polar Radial Lines'),
          Slider(
            value: _polarRadialLineCount.toDouble(),
            min: 4,
            max: 24,
            divisions: 10,
            label: _polarRadialLineCount.toString(),
            onChanged: (val) =>
                _setState(() => _polarRadialLineCount = val.round()),
          ),
          SwitchListTile(
            title: const Text('Radius Labels'),
            value: _showPolarRadiusLabels,
            onChanged: (val) => _setState(() => _showPolarRadiusLabels = val),
          ),
        ],
      ],
    );
  }

  Widget _buildAxisSettings(ThemeData theme) {
    return _buildCard(
      title: 'Axis Configuration',
      icon: Icons.border_all,
      children: [
        TextField(
          decoration: const InputDecoration(labelText: 'X-Axis Label'),
          controller: _xLabelCtrl,
          onSubmitted: (val) => _setState(() => _xLabel = val),
        ),
        TextField(
          decoration: const InputDecoration(
            labelText: 'X-Axis Step (Empty for auto)',
          ),
          keyboardType: TextInputType.number,
          controller: _xStepCtrl,
          onSubmitted: (val) => _setState(() => _xStep = double.tryParse(val)),
        ),
        SwitchListTile(
          title: const Text('Show X Axis'),
          value: _showXAxis,
          onChanged: (val) => _setState(() => _showXAxis = val),
        ),
        SwitchListTile(
          title: const Text('Show X Ticks'),
          value: _showXTickLabels,
          onChanged: (val) => _setState(() => _showXTickLabels = val),
        ),
        SwitchListTile(
          title: const Text('Show X Minor Ticks'),
          value: _xShowMinorTicks,
          onChanged: (val) => _setState(() => _xShowMinorTicks = val),
        ),
        SwitchListTile(
          title: const Text('Use X Pi Labels'),
          value: _useXPiLabels,
          onChanged: (val) => _setState(() => _useXPiLabels = val),
        ),
        DropdownButtonFormField<ArrowDirection>(
          initialValue: _xArrows,
          decoration: const InputDecoration(labelText: 'X Axis Arrows'),
          items: ArrowDirection.values
              .map((a) => DropdownMenuItem(value: a, child: Text(a.name)))
              .toList(),
          onChanged: (val) => _setState(() {
            if (val != null) _xArrows = val;
          }),
        ),
        DropdownButtonFormField<PlotLineStyle>(
          initialValue: _xAxisLineStyle,
          decoration: const InputDecoration(labelText: 'X Axis Line Style'),
          items: PlotLineStyle.values
              .map((s) => DropdownMenuItem(value: s, child: Text(s.name)))
              .toList(),
          onChanged: (val) => _setState(() {
            if (val != null) _xAxisLineStyle = val;
          }),
        ),
        DropdownButtonFormField<AxisSpineExtent>(
          initialValue: _xSpineExtent,
          decoration: const InputDecoration(labelText: 'X Axis Half'),
          items: AxisSpineExtent.values
              .map((h) => DropdownMenuItem(value: h, child: Text(h.name)))
              .toList(),
          onChanged: (val) => _setState(() {
            if (val != null) _xSpineExtent = val;
          }),
        ),
        DropdownButtonFormField<ArrowHeadStyle>(
          initialValue: _xArrowHead,
          decoration: const InputDecoration(labelText: 'X Arrow Head'),
          items: ArrowHeadStyle.values
              .map((h) => DropdownMenuItem(value: h, child: Text(h.name)))
              .toList(),
          onChanged: (val) => _setState(() {
            if (val != null) _xArrowHead = val;
          }),
        ),
        const Text('X Label Font Size'),
        Slider(
          value: _xAxisLabelFontSize,
          min: 8,
          max: 24,
          divisions: 16,
          label: _xAxisLabelFontSize.toStringAsFixed(0),
          onChanged: (val) => _setState(() => _xAxisLabelFontSize = val),
        ),
        const Text('X Tick Font Size'),
        Slider(
          value: _xAxisTickFontSize,
          min: 6,
          max: 20,
          divisions: 14,
          label: _xAxisTickFontSize.toStringAsFixed(0),
          onChanged: (val) => _setState(() => _xAxisTickFontSize = val),
        ),
        const Divider(height: 24),
        TextField(
          decoration: const InputDecoration(labelText: 'Y-Axis Label'),
          controller: _yLabelCtrl,
          onSubmitted: (val) => _setState(() => _yLabel = val),
        ),
        TextField(
          decoration: const InputDecoration(
            labelText: 'Y-Axis Step (Empty for auto)',
          ),
          keyboardType: TextInputType.number,
          controller: _yStepCtrl,
          onSubmitted: (val) => _setState(() => _yStep = double.tryParse(val)),
        ),
        SwitchListTile(
          title: const Text('Show Y Axis'),
          value: _showYAxis,
          onChanged: (val) => _setState(() => _showYAxis = val),
        ),
        SwitchListTile(
          title: const Text('Show Y Ticks'),
          value: _showYTickLabels,
          onChanged: (val) => _setState(() => _showYTickLabels = val),
        ),
        SwitchListTile(
          title: const Text('Show Y Minor Ticks'),
          value: _yShowMinorTicks,
          onChanged: (val) => _setState(() => _yShowMinorTicks = val),
        ),
        SwitchListTile(
          title: const Text('Use Y Pi Labels'),
          value: _useYPiLabels,
          onChanged: (val) => _setState(() => _useYPiLabels = val),
        ),
        DropdownButtonFormField<ArrowDirection>(
          initialValue: _yArrows,
          decoration: const InputDecoration(labelText: 'Y Axis Arrows'),
          items: ArrowDirection.values
              .map((a) => DropdownMenuItem(value: a, child: Text(a.name)))
              .toList(),
          onChanged: (val) => _setState(() {
            if (val != null) _yArrows = val;
          }),
        ),
        DropdownButtonFormField<PlotLineStyle>(
          initialValue: _yAxisLineStyle,
          decoration: const InputDecoration(labelText: 'Y Axis Line Style'),
          items: PlotLineStyle.values
              .map((s) => DropdownMenuItem(value: s, child: Text(s.name)))
              .toList(),
          onChanged: (val) => _setState(() {
            if (val != null) _yAxisLineStyle = val;
          }),
        ),
        DropdownButtonFormField<AxisSpineExtent>(
          initialValue: _ySpineExtent,
          decoration: const InputDecoration(labelText: 'Y Axis Half'),
          items: AxisSpineExtent.values
              .map((h) => DropdownMenuItem(value: h, child: Text(h.name)))
              .toList(),
          onChanged: (val) => _setState(() {
            if (val != null) _ySpineExtent = val;
          }),
        ),
        DropdownButtonFormField<ArrowHeadStyle>(
          initialValue: _yArrowHead,
          decoration: const InputDecoration(labelText: 'Y Arrow Head'),
          items: ArrowHeadStyle.values
              .map((h) => DropdownMenuItem(value: h, child: Text(h.name)))
              .toList(),
          onChanged: (val) => _setState(() {
            if (val != null) _yArrowHead = val;
          }),
        ),
        const Text('Y Label Font Size'),
        Slider(
          value: _yAxisLabelFontSize,
          min: 8,
          max: 24,
          divisions: 16,
          label: _yAxisLabelFontSize.toStringAsFixed(0),
          onChanged: (val) => _setState(() => _yAxisLabelFontSize = val),
        ),
        const Text('Y Tick Font Size'),
        Slider(
          value: _yAxisTickFontSize,
          min: 6,
          max: 20,
          divisions: 14,
          label: _yAxisTickFontSize.toStringAsFixed(0),
          onChanged: (val) => _setState(() => _yAxisTickFontSize = val),
        ),
      ],
    );
  }

  Widget _buildScaleSettings(ThemeData theme) {
    return _buildCard(
      title: 'Scale Configuration',
      icon: Icons.linear_scale,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 8.0, bottom: 4.0),
          child: Text('X Scale'),
        ),
        SegmentedButton<ScaleType>(
          segments: ScaleType.values
              .map((s) => ButtonSegment(value: s, label: Text(s.name)))
              .toList(),
          selected: {_xScale},
          onSelectionChanged: (set) => _setState(() => _xScale = set.first),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 16.0, bottom: 4.0),
          child: Text('Y Scale'),
        ),
        SegmentedButton<ScaleType>(
          segments: ScaleType.values
              .map((s) => ButtonSegment(value: s, label: Text(s.name)))
              .toList(),
          selected: {_yScale},
          onSelectionChanged: (set) => _setState(() => _yScale = set.first),
        ),
        DropdownButtonFormField<AxisType>(
          initialValue: _xAxisType,
          decoration: const InputDecoration(labelText: 'X Axis Type'),
          items: AxisType.values
              .map((t) => DropdownMenuItem(value: t, child: Text(t.name)))
              .toList(),
          onChanged: (val) => _setState(() {
            if (val != null) _xAxisType = val;
          }),
        ),
        DropdownButtonFormField<AxisType>(
          initialValue: _yAxisType,
          decoration: const InputDecoration(labelText: 'Y Axis Type'),
          items: AxisType.values
              .map((t) => DropdownMenuItem(value: t, child: Text(t.name)))
              .toList(),
          onChanged: (val) => _setState(() {
            if (val != null) _yAxisType = val;
          }),
        ),
        DropdownButtonFormField<AngleUnit>(
          initialValue: _angleUnit,
          decoration: const InputDecoration(labelText: 'Trig Angle Unit'),
          items: AngleUnit.values
              .map((u) => DropdownMenuItem(value: u, child: Text(u.name)))
              .toList(),
          onChanged: (val) => _setState(() {
            if (val != null) _angleUnit = val;
          }),
        ),
      ],
    );
  }

  Widget _buildRightAxisSettings(ThemeData theme) {
    return _buildCard(
      title: 'Right Y-Axis',
      icon: Icons.swap_horiz,
      children: [
        SwitchListTile(
          title: const Text('Enable Right Y-Axis'),
          value: _showRightAxis,
          onChanged: (val) => _setState(() => _showRightAxis = val),
        ),
        if (_showRightAxis) ...[
          Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(labelText: 'yMin'),
                  keyboardType: TextInputType.number,
                  controller: _rightYMinCtrl,
                  onSubmitted: (val) => _setState(
                    () => _rightYMin = double.tryParse(val) ?? _rightYMin,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(labelText: 'yMax'),
                  keyboardType: TextInputType.number,
                  controller: _rightYMaxCtrl,
                  onSubmitted: (val) => _setState(
                    () => _rightYMax = double.tryParse(val) ?? _rightYMax,
                  ),
                ),
              ),
            ],
          ),
          TextField(
            decoration: const InputDecoration(labelText: 'Label'),
            controller: _rightYLabelCtrl,
            onSubmitted: (val) => _setState(() => _rightYLabel = val),
          ),
          SwitchListTile(
            title: const Text('Show Numeric Labels'),
            value: _showRightAxisLabels,
            onChanged: (val) => _setState(() => _showRightAxisLabels = val),
          ),
          DropdownButtonFormField<PlotLineStyle>(
            initialValue: _rightYAxisLineStyle,
            decoration: const InputDecoration(
              labelText: 'Right Y Axis Line Style',
            ),
            items: PlotLineStyle.values
                .map((s) => DropdownMenuItem(value: s, child: Text(s.name)))
                .toList(),
            onChanged: (val) => _setState(() {
              if (val != null) _rightYAxisLineStyle = val;
            }),
          ),
        ],
      ],
    );
  }
}
