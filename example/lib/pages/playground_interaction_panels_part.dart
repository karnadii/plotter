part of 'playground_page.dart';

extension _PlaygroundInteractionExt on _PlaygroundPageState {
  Widget _buildAnnotationsSettings(ThemeData theme) {
    return _buildCard(
      title: 'Annotations',
      icon: Icons.add_location_alt,
      children: [
        for (int i = 0; i < _annotations.length; i++) ...[
          _buildAnnotationRow(i),
          const Divider(height: 16),
        ],
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Point'),
              onPressed: () => _setState(() {
                _annotations.add(_AnnotationItem(type: 'point'));
              }),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.vertical_align_center),
              label: const Text('V-Line'),
              onPressed: () => _setState(() {
                _annotations.add(_AnnotationItem(type: 'vline'));
              }),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.horizontal_rule),
              label: const Text('H-Line'),
              onPressed: () => _setState(() {
                _annotations.add(_AnnotationItem(type: 'hline'));
              }),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.text_fields),
              label: const Text('Text'),
              onPressed: () => _setState(() {
                _annotations.add(_AnnotationItem(type: 'text'));
              }),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAnnotationRow(int i) {
    final item = _annotations[i];
    final typeLabel = switch (item.type) {
      'point' => 'Point',
      'vline' => 'Vertical Line',
      'hline' => 'Horizontal Line',
      'text' => 'Text',
      _ => item.type,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                typeLabel,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Remove',
              onPressed: () => _setState(() {
                item.dispose();
                _annotations.removeAt(i);
              }),
            ),
          ],
        ),
        if (item.type == 'point' || item.type == 'text')
          Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(labelText: 'x'),
                  keyboardType: TextInputType.number,
                  controller: item.a,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(labelText: 'y'),
                  keyboardType: TextInputType.number,
                  controller: item.b,
                ),
              ),
            ],
          )
        else
          TextField(
            decoration: InputDecoration(
              labelText: item.type == 'vline' ? 'x' : 'y',
            ),
            keyboardType: TextInputType.number,
            controller: item.a,
          ),
        if (item.type == 'point')
          TextField(
            decoration: const InputDecoration(labelText: 'Label'),
            controller: item.c,
          ),
        if (item.type == 'vline' || item.type == 'hline')
          TextField(
            decoration: const InputDecoration(labelText: 'Label'),
            controller: item.b,
          ),
        if (item.type == 'text')
          TextField(
            decoration: const InputDecoration(labelText: 'Text'),
            controller: item.c,
          ),
      ],
    );
  }

  Widget _buildDraggablePointsSettings(ThemeData theme) {
    return _buildCard(
      title: 'Draggable Points',
      icon: Icons.drag_indicator,
      children: [
        for (int i = 0; i < _draggablePoints.length; i++) ...[
          Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(labelText: 'x param'),
                  controller: _draggablePoints[i].xParam,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(labelText: 'y param'),
                  controller: _draggablePoints[i].yParam,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _setState(() {
                  _draggablePoints[i].dispose();
                  _draggablePoints.removeAt(i);
                }),
              ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Add Draggable Point'),
          onPressed: () =>
              _setState(() => _draggablePoints.add(_DraggableItem())),
        ),
        const SizedBox(height: 8),
        const Text(
          'Bind a DraggablePoint to two parameters (e.g. a, b). Use the '
          'animated slider card to animate those parameters.',
          style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic),
        ),
      ],
    );
  }

  Widget _buildInteractionSettings(ThemeData theme) {
    return _buildCard(
      title: 'PlotInteraction Options',
      icon: Icons.touch_app,
      children: [
        SwitchListTile(
          title: const Text('Pan'),
          value: _enablePan,
          onChanged: (val) => _setState(() => _enablePan = val),
        ),
        SwitchListTile(
          title: const Text('Zoom'),
          value: _enableZoom,
          onChanged: (val) => _setState(() => _enableZoom = val),
        ),
        SwitchListTile(
          title: const Text('Zoom-to-Rect'),
          value: _enableZoomToRect,
          onChanged: (val) => _setState(() => _enableZoomToRect = val),
        ),
        SwitchListTile(
          title: const Text('Keyboard Shortcuts'),
          value: _enableKeyboard,
          onChanged: (val) => _setState(() => _enableKeyboard = val),
        ),
        SwitchListTile(
          title: const Text('Crosshair'),
          value: _enableCrosshair,
          onChanged: (val) => _setState(() => _enableCrosshair = val),
        ),
        SwitchListTile(
          title: const Text('Snap to Curve'),
          value: _enableSnapToCurve,
          onChanged: (val) => _setState(() => _enableSnapToCurve = val),
        ),
        SwitchListTile(
          title: const Text('Show POI markers'),
          subtitle: const Text(
            'Master switch — every series with POI data shows its dots',
          ),
          value: _enableInterestPoints,
          onChanged: (val) => _setState(() => _enableInterestPoints = val),
        ),
        SwitchListTile(
          title: const Text('Snap to Grid'),
          value: _enableSnapToGrid,
          onChanged: (val) => _setState(() => _enableSnapToGrid = val),
        ),
        SwitchListTile(
          title: const Text('Scroll Zoom'),
          value: _enableScrollZoom,
          onChanged: (val) => _setState(() => _enableScrollZoom = val),
        ),
        SwitchListTile(
          title: const Text('Zoom Controls'),
          value: _showZoomControls,
          onChanged: (val) => _setState(() => _showZoomControls = val),
        ),
        SwitchListTile(
          title: const Text('Fullscreen Button'),
          value: _showFullscreenButton,
          onChanged: (val) => _setState(() => _showFullscreenButton = val),
        ),
        SwitchListTile(
          title: const Text('Help Button'),
          value: _showHelpButton,
          onChanged: (val) => _setState(() => _showHelpButton = val),
        ),
        SwitchListTile(
          title: const Text('Tangent Line on Snap'),
          value: _showTangentOnSnap,
          onChanged: (val) => _setState(() => _showTangentOnSnap = val),
        ),
        SwitchListTile(
          title: const Text('Defer Update during Pan'),
          value: _deferSeriesUpdateDuringPan,
          onChanged: (val) =>
              _setState(() => _deferSeriesUpdateDuringPan = val),
        ),
        SwitchListTile(
          title: const Text('Autofocus (keyboard on mount)'),
          value: _autofocus,
          onChanged: (val) => _setState(() => _autofocus = val),
        ),
        SwitchListTile(
          title: const Text('Unbounded Pan'),
          subtitle: const Text('Skip ±1.5× bounds clamp'),
          value: _unboundedPan,
          onChanged: (val) => _setState(() => _unboundedPan = val),
        ),
        SwitchListTile(
          title: const Text('Unbounded Zoom'),
          subtitle: const Text('Skip min/max zoom clamp'),
          value: _unboundedZoom,
          onChanged: (val) => _setState(() => _unboundedZoom = val),
        ),
        const Text('Min Zoom'),
        Slider(
          value: _minZoom,
          min: 0.01,
          max: 1.0,
          divisions: 100,
          label: _minZoom.toStringAsFixed(2),
          onChanged: (val) => _setState(() => _minZoom = val),
        ),
        const Text('Max Zoom'),
        Slider(
          value: _maxZoom,
          min: 1.0,
          max: 200.0,
          divisions: 199,
          label: _maxZoom.toStringAsFixed(0),
          onChanged: (val) => _setState(() => _maxZoom = val),
        ),
      ],
    );
  }
}
