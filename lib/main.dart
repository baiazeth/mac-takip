import 'package:flutter/material.dart';

import 'app_state.dart';
import 'native_bridge.dart';
import 'screens/devices_screen.dart';
import 'screens/history_screen.dart';
import 'screens/scan_screen.dart';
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
    _state = AppState(NativeBridge());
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
      title: 'MAC Takip',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0D9488),
          brightness: Brightness.dark,
        ),
      ),
      home: ListenableBuilder(
        listenable: _state,
        builder: (context, _) {
          final wifi = _state.wifi;
          return Scaffold(
            appBar: AppBar(
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('MAC Takip'),
                  Text(
                    wifi.ssid.isNotEmpty
                        ? wifi.ssid
                        : (wifi.isConnected ? 'Wi-Fi bağlı' : 'Wi-Fi bağlı değil'),
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: 'Ağı tara',
                  icon: _state.isScanning
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.radar),
                  onPressed: _state.isScanning ? null : () => _state.runScan(),
                ),
              ],
            ),
            body: IndexedStack(
              index: _selectedIndex,
              children: [
                ScanScreen(state: _state),
                DevicesScreen(state: _state),
                HistoryScreen(state: _state),
                ToolsScreen(state: _state),
              ],
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (index) {
                setState(() => _selectedIndex = index);
              },
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.radar_outlined),
                  selectedIcon: Icon(Icons.radar),
                  label: 'Tarama',
                ),
                NavigationDestination(
                  icon: const Icon(Icons.devices_outlined),
                  selectedIcon: const Icon(Icons.devices),
                  label: 'Cihazlarım',
                  // Bilinmeyen cihaz sayısını rozet olarak göster
                  tooltip: _state.unknownCount > 0
                      ? '${_state.unknownCount} bilinmeyen cihaz'
                      : 'Cihazlarım',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.history_outlined),
                  selectedIcon: Icon(Icons.history),
                  label: 'Geçmiş',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.tune_outlined),
                  selectedIcon: Icon(Icons.tune),
                  label: 'Araçlar',
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
