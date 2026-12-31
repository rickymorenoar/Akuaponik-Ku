import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

class MainShellScreen extends StatelessWidget {
  const MainShellScreen({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Symbols.dashboard),
            selectedIcon: Icon(Symbols.dashboard),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Symbols.devices),
            selectedIcon: Icon(Symbols.devices),
            label: 'Alat',
          ),
          NavigationDestination(
            icon: Icon(Symbols.receipt_long),
            selectedIcon: Icon(Symbols.receipt_long),
            label: 'Log',
          ),
          NavigationDestination(
            icon: Icon(Symbols.menu_book),
            selectedIcon: Icon(Symbols.menu_book),
            label: 'Panduan',
          ),
        ],
      ),
    );
  }
}
