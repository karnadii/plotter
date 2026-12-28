import 'package:material_ui/material_ui.dart';

import 'home_page.dart';

void main() {
  runApp(const PlotDemoApp());
}

class PlotDemoApp extends StatefulWidget {
  const PlotDemoApp({super.key});

  @override
  State<PlotDemoApp> createState() => _PlotDemoAppState();
}

class _PlotDemoAppState extends State<PlotDemoApp> {
  ThemeMode _themeMode = ThemeMode.system;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Plotter Gallery',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xff006c64),
          brightness: Brightness.light,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xff006c64),
          brightness: Brightness.dark,
        ),
      ),
      home: HomePage(
        themeMode: _themeMode,
        onThemeChanged: (m) => setState(() => _themeMode = m),
      ),
    );
  }
}
