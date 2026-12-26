import 'package:flutter/material.dart';
import '../services/assistant_controller.dart';
import 'character_tab.dart';
import 'memory_tab.dart';
import 'settings_tab.dart';
import 'skills_tab.dart';
import 'voice_chat_tab.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller});
  final AssistantController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final accent = c.activeCharacter.accentColor;

    final tabs = [
      VoiceChatTab(controller: c),
      MemoryTab(controller: c),
      SkillsTab(controller: c, onOpenChat: () => setState(() => _tabIndex = 0)),
      CharacterTab(controller: c, onSelected: () => setState(() => _tabIndex = 0)),
      SettingsTab(controller: c),
    ];

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF070C18),
            Color(0xFF0A1224),
            Color(0xFF060A14),
          ],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: IndexedStack(
            index: _tabIndex,
            children: tabs,
          ),
        ),
        bottomNavigationBar: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: const Color(0xFF0A1020),
            indicatorColor: accent.withValues(alpha: 0.2),
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? accent : Colors.white54,
              );
            }),
            iconTheme: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return IconThemeData(color: selected ? accent : Colors.white54, size: 22);
            }),
          ),
          child: NavigationBar(
            selectedIndex: _tabIndex,
            height: 66,
            onDestinationSelected: (i) => setState(() => _tabIndex = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.graphic_eq_rounded),
                label: 'VOICE',
              ),
              NavigationDestination(
                icon: Icon(Icons.psychology_outlined),
                selectedIcon: Icon(Icons.psychology_rounded),
                label: 'MEMORY',
              ),
              NavigationDestination(
                icon: Icon(Icons.bolt_outlined),
                selectedIcon: Icon(Icons.bolt_rounded),
                label: 'SKILLS',
              ),
              NavigationDestination(
                icon: Icon(Icons.auto_awesome_outlined),
                selectedIcon: Icon(Icons.auto_awesome_rounded),
                label: 'PERSONA',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings_rounded),
                label: 'SETTING',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
