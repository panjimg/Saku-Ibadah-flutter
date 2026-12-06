import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  runApp(const SakuIbadahApp());
}

class SakuIbadahApp extends StatelessWidget {
  const SakuIbadahApp({super.key});

  @override
  Widget build(BuildContext context) {
    const emerald = Color(0xFF047857);

    return MaterialApp(
      title: 'SakuIbadah',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: emerald,
          primary: emerald,
          secondary: const Color(0xFF14B8A6),
          surface: Colors.white,
        ),
        scaffoldBackgroundColor: const Color(0xFFF4F8F6),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF4F8F6),
          foregroundColor: Color(0xFF12352B),
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFE7EFEB)),
          ),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
