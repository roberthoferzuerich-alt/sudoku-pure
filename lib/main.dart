import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sudoku/ui/screens/home_screen.dart';
import 'providers/game_provider.dart';
import 'providers/multi_game_provider.dart';

void main() async {
  // 1. WICHTIG: Stellt sicher, dass die Flutter-Engine bereit ist (für SQLite & Provider)
  WidgetsFlutterBinding.ensureInitialized();

  runApp(
    // 2. Hier werden die Provider über die gesamte App "gespannt"
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => GameProvider()),
        ChangeNotifierProvider(create: (_) => MultiGameProvider()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sudoku Flutter',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.blue, useMaterial3: true),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      themeMode:
          ThemeMode.system, // Passt sich automatisch den Systemeinstellungen an
      home: const HomeScreen(), // Hier startet deine App
    );
  }
}
