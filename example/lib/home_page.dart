import 'package:material_ui/material_ui.dart';
import 'package:plotter/plotter.dart';

import 'catalog.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.themeMode,
    required this.onThemeChanged,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _search = TextEditingController();
  Category? _category;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _search.text.trim().toLowerCase();
    final featured = _category == null && playground.matches(query);
    final groups = <Category, List<Demo>>{};
    for (final category in Category.values) {
      if (_category != null && _category != category) continue;
      final matches = category.heading.toLowerCase().contains(query)
          ? category.demos
          : category.demos.where((demo) => demo.matches(query)).toList();
      if (matches.isNotEmpty) groups[category] = matches;
    }

    final search = TextField(
      controller: _search,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.search),
        hintText: 'Search demos',
        filled: true,
        fillColor: theme.colorScheme.surfaceContainer,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        suffixIcon: _search.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                onPressed: () => setState(_search.clear),
                icon: const Icon(Icons.close),
              ),
      ),
    );
    final (icon, next) = switch (widget.themeMode) {
      ThemeMode.system => (Icons.brightness_auto_outlined, ThemeMode.light),
      ThemeMode.light => (Icons.light_mode_outlined, ThemeMode.dark),
      ThemeMode.dark => (Icons.dark_mode_outlined, ThemeMode.system),
    };

    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1184),
            child: LayoutBuilder(
              builder: (context, box) {
                if (box.maxWidth < 160 || box.maxHeight == 0) {
                  return const SizedBox.shrink();
                }
                final compact = box.maxWidth < 680;
                final width = box.maxWidth - (compact ? 32 : 64);
                final columns = (width / 328).floor().clamp(1, 3);
                final cardWidth = (width - 12 * (columns - 1)) / columns;
                return ListView(
                  padding: EdgeInsets.fromLTRB(
                    compact ? 16 : 32,
                    16,
                    compact ? 16 : 32,
                    48,
                  ),
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.auto_graph,
                          color: theme.colorScheme.primary,
                          size: 32,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Plotter',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (!compact) SizedBox(width: 320, child: search),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Use ${next.name} theme',
                          onPressed: () => widget.onThemeChanged(next),
                          icon: Icon(icon),
                        ),
                      ],
                    ),
                    if (compact) ...[const SizedBox(height: 12), search],
                    const SizedBox(height: 20),
                    if (featured) ...[
                      const _PlaygroundBanner(),
                      const SizedBox(height: 20),
                    ],
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final category in [null, ...Category.values])
                          ChoiceChip(
                            padding: compact
                                ? const EdgeInsets.symmetric(horizontal: 4)
                                : null,
                            showCheckmark: false,
                            selected: _category == category,
                            label: Text(category?.label ?? 'All'),
                            onSelected: (selected) => setState(
                              () => _category = selected ? category : null,
                            ),
                          ),
                      ],
                    ),
                    if (!featured && groups.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 48),
                        child: Column(
                          children: [
                            const Text('No matching demos'),
                            TextButton(
                              onPressed: () => setState(() {
                                _search.clear();
                                _category = null;
                              }),
                              child: const Text('Clear filters'),
                            ),
                          ],
                        ),
                      ),
                    for (final entry in groups.entries) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 28, bottom: 12),
                        child: Semantics(
                          header: true,
                          child: Text(
                            entry.key.heading,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final demo in entry.value)
                            SizedBox(
                              width: cardWidth,
                              child: _DemoCard(demo, entry.key.color),
                            ),
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _PlaygroundBanner extends StatelessWidget {
  const _PlaygroundBanner();

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xff102b3b);
    const mint = Color(0xff7ff4cb);
    final theme = Theme.of(context).textTheme;
    return Material(
      color: ink,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 680;
          final intro = Padding(
            padding: EdgeInsets.all(wide ? 32 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  playground.title,
                  style: theme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  playground.description,
                  style: theme.bodyLarge?.copyWith(
                    color: const Color(0xffcee1ed),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: mint,
                    foregroundColor: ink,
                  ),
                  onPressed: () => playground.open(context),
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text('Open playground'),
                ),
              ],
            ),
          );
          final chart = ExcludeSemantics(
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: wide ? Alignment.centerLeft : Alignment.topCenter,
                  end: wide ? Alignment.centerRight : Alignment.bottomCenter,
                  colors: const [ink, Color(0x00102b3b)],
                  stops: [0, wide ? .16 : .32],
                ),
              ),
              child: StaticPlot(
                theme: PlotTheme.dark().copyWith(
                  backgroundColor: ink,
                  axisColor: Colors.white38,
                  padding: EdgeInsets.zero,
                  legend: LegendStyle.hidden,
                ),
                xAxis: AxisStyle.noLabels,
                yAxis: AxisStyle.noLabels,
                viewport: const ViewportSpec(
                  xMin: -10,
                  xMax: 10,
                  yMin: -11,
                  yMax: 11,
                  lockAspectRatio: false,
                ),
                spec: PlotSpec(
                  series: [
                    FunctionSeries(
                      expression: 'x*sin(x)',
                      color: mint,
                      lineWidth: 3,
                    ),
                    FunctionSeries(
                      expression: '-x*sin(x)',
                      color: const Color(0xff82a6ff),
                      lineWidth: 2,
                    ),
                  ],
                ),
              ),
            ),
          );
          return wide
              ? Stack(
                  children: [
                    SizedBox(width: box.maxWidth * .45, child: intro),
                    Positioned.fill(left: box.maxWidth * .45, child: chart),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    intro,
                    SizedBox(height: 116, child: chart),
                  ],
                );
        },
      ),
    );
  }
}

class _DemoCard extends StatelessWidget {
  const _DemoCard(this.demo, this.accent);
  final Demo demo;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = theme.brightness == Brightness.light
        ? accent
        : Color.lerp(accent, Colors.white, .55)!;
    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => demo.open(context),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 112),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: color.withValues(alpha: .12),
                  foregroundColor: color,
                  child: Icon(demo.icon),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        demo.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        demo.description,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  color: scheme.onSurfaceVariant,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
