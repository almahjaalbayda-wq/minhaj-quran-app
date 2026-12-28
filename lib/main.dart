import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/home_shell.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MinhajQuranApp());
}

class MinhajQuranApp extends StatefulWidget {
  const MinhajQuranApp({super.key});

  @override
  State<MinhajQuranApp> createState() => _MinhajQuranAppState();
}

class _MinhajQuranAppState extends State<MinhajQuranApp> {
  bool _isDark = false;
  double _fontSize = 24;
  String _defaultTafsir = 'ar.muyassar';
  String _defaultReciter = 'ar.alafasy';

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _isDark = prefs.getBool('pref_dark') ?? false;
      _fontSize = prefs.getDouble('pref_font_size') ?? 24;
      _defaultTafsir = prefs.getString('pref_tafsir') ?? 'ar.muyassar';
      _defaultReciter = prefs.getString('pref_reciter') ?? 'ar.alafasy';
    });
  }

  Future<void> _setDark(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('pref_dark', v);
    setState(() => _isDark = v);
  }

  Future<void> _setFontSize(double v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('pref_font_size', v);
    setState(() => _fontSize = v);
  }

  Future<void> _setTafsir(String v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pref_tafsir', v);
    setState(() => _defaultTafsir = v);
  }

  Future<void> _setReciter(String v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pref_reciter', v);
    setState(() => _defaultReciter = v);
  }

  @override
  Widget build(BuildContext context) {
    const brandGreen = Color(0xFF0F4D3A);
    const brandGold = Color(0xFFC9A24A);

    final lightTheme = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: brandGreen,
        primary: brandGreen,
        secondary: brandGold,
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: const Color(0xFFF8F5EC),
      textTheme: GoogleFonts.cairoTextTheme(),
      appBarTheme: const AppBarTheme(
        backgroundColor: brandGreen,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
    );

    final darkTheme = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: brandGreen,
        primary: const Color(0xFF28A47B),
        secondary: brandGold,
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: const Color(0xFF0D1713),
      textTheme: GoogleFonts.cairoTextTheme(ThemeData.dark().textTheme),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF0A2E22),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'القرآن والتفاسير — منهاج الهدى',
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: _isDark ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: HomeShell(
        isDark: _isDark,
        fontSize: _fontSize,
        defaultTafsir: _defaultTafsir,
        defaultReciter: _defaultReciter,
        onThemeChanged: _setDark,
        onFontSizeChanged: _setFontSize,
        onTafsirChanged: _setTafsir,
        onReciterChanged: _setReciter,
      ),
    );
  }
}
