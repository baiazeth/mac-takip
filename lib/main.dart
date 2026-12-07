import 'package:flutter/material.dart';

import 'app_state.dart';
import 'espn_api.dart';
import 'native_bridge.dart';
import 'screens/favorites_screen.dart';
import 'screens/leagues_screen.dart';
import 'screens/matches_screen.dart';
import 'screens/tools_screen.dart';

void main() {
  runApp(const MacTakipApp());
}

class MacTakipApp extends StatefulWidget {
  const MacTakipApp({super.key});

  @override
  State<MacTakipApp> createState() => _MacTakipAppState();
}

class _MacTakipAppState extends State<MacTakipApp> {
  late final AppState _state;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _state = AppState(NativeBridge(), EspnApi());
    _state.load();
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Maç Takip',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF16A34A),
          brightness: Brightness.dark,
        ),
      ),
      home: ListenableBuilder(
        listenable: _state,
        builder: (context, _) {
          return Scaffold(
            appBar: AppBar(
              title: Row(
                children: [
                  const Icon(Icons.sports_soccer),
                  const SizedBox(width: 8),
                  const Text('Maç Takip'),
                  if (_state.liveCount > 0) ...[
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'CANLI ${_state.liveCount}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                IconButton(
                  tooltip: 'Yenile',
                  icon: _state.isLoadingMatches
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh),
                  onPressed: _state.isLoadingMatches
                      ? null
                      : () => _state.refreshMatches(),
                ),
              ],
            ),
            body: IndexedStack(
              index: _selectedIndex,
              children: [
                MatchesScreen(state: _state),
                LeaguesScreen(state: _state),
                FavoritesScreen(state: _state),
                ToolsScreen(state: _state),
              ],
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (index) {
                setState(() => _selectedIndex = index);
                if (index == 2) {
                  _state.refreshUpcomingFavorites();
                }
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.sports_soccer_outlined),
                  selectedIcon: Icon(Icons.sports_soccer),
                  label: 'Maçlar',
                ),
                NavigationDestination(
                  icon: Icon(Icons.leaderboard_outlined),
                  selectedIcon: Icon(Icons.leaderboard),
                  label: 'Ligler',
                ),
                NavigationDestination(
                  icon: Icon(Icons.star_outline),
                  selectedIcon: Icon(Icons.star),
                  label: 'Takip',
                ),
                NavigationDestination(
                  icon: Icon(Icons.tune_outlined),
                  selectedIcon: Icon(Icons.tune),
                  label: 'Ayarlar',
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
