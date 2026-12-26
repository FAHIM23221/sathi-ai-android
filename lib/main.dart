import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/home_screen.dart';
import 'services/assistant_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF0A1020),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const SathiAiApp());
}

class SathiAiApp extends StatefulWidget {
  const SathiAiApp({super.key});

  @override
  State<SathiAiApp> createState() => _SathiAiAppState();
}

class _SathiAiAppState extends State<SathiAiApp> with WidgetsBindingObserver {
  final AssistantController _controller = AssistantController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.init();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final isForeground = state == AppLifecycleState.resumed;
    _controller.setAppForeground(isForeground);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final accent = _controller.activeCharacter.accentColor;
        return MaterialApp(
          title: 'Sathi AI',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            brightness: Brightness.dark,
            useMaterial3: true,
            colorScheme: ColorScheme.dark(
              primary: accent,
              secondary: const Color(0xFF8B5CF6),
              surface: const Color(0xFF0E1528),
            ),
            scaffoldBackgroundColor: const Color(0xFF070C18),
            filledButtonTheme: FilledButtonThemeData(
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: const Color(0xFF06101F),
                textStyle: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          home: _controller.initialized
              ? HomeScreen(controller: _controller)
              : const _SplashLoader(),
        );
      },
    );
  }
}

class _SplashLoader extends StatelessWidget {
  const _SplashLoader();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF070C18),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Color(0xFF22D3EE)),
            SizedBox(height: 16),
            Text(
              'সাথী AI তৈরি হচ্ছে...',
              style: TextStyle(color: Colors.white70, fontSize: 15),
            ),
          ],
        ),
      ),
    );
  }
}
