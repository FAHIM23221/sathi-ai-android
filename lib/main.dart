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
          home: !_controller.initialized
              ? const _SplashLoader()
              : (!_controller.isUnlocked
                  ? _PinLockScreen(controller: _controller)
                  : HomeScreen(controller: _controller)),
        );
      },
    );
  }
}

class _PinLockScreen extends StatefulWidget {
  const _PinLockScreen({required this.controller});
  final AssistantController controller;

  @override
  State<_PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<_PinLockScreen> {
  final TextEditingController _pinCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  void _tryUnlock() {
    final ok = widget.controller.unlockWithPin(_pinCtrl.text);
    if (!ok) {
      setState(() {
        _error = 'পিন মেলেনি—আবার চেষ্টা করুন';
        _pinCtrl.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.controller.activeCharacter.accentColor;
    return Scaffold(
      backgroundColor: const Color(0xFF070C18),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_rounded, size: 52, color: accent),
                const SizedBox(height: 14),
                const Text(
                  'Sathi AI লক করা আছে',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white),
                ),
                const SizedBox(height: 6),
                const Text(
                  'আপনার ৪-সংখ্যার প্রাইভেসি পিন দিন',
                  style: TextStyle(fontSize: 13, color: Colors.white60),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _pinCtrl,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 4,
                  textAlign: TextAlign.center,
                  autofocus: true,
                  style: const TextStyle(color: Colors.white, fontSize: 26, letterSpacing: 12),
                  onSubmitted: (_) => _tryUnlock(),
                  decoration: InputDecoration(
                    counterText: '',
                    filled: true,
                    fillColor: const Color(0xFF141E36),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: accent.withValues(alpha: 0.4)),
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(_error!, style: const TextStyle(color: Color(0xFFF59E0B), fontSize: 13)),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _tryUnlock,
                    child: const Text('আনলক করুন'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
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
