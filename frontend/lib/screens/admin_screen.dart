import 'package:boundingbox/api/api_admin.dart';
import 'package:boundingbox/constants.dart';
import 'package:boundingbox/screens/admin_media_tab.dart';
import 'package:boundingbox/screens/admin_stats_tab.dart';
import 'package:boundingbox/screens/admin_users_tab.dart';
import 'package:boundingbox/screens/media_list_screen.dart';
import 'package:boundingbox/widgets/drawer.dart';
import 'package:flutter/material.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  int _selectedIndex = 0;
  final Map<int, Widget> _tabs = {};

  Widget _tabFor(int index) => _tabs.putIfAbsent(
    index,
    () => switch (index) {
      0 => const AdminStatsTab(),
      1 => const AdminUsersTab(),
      _ => MediaListScreen(api: ApiAdmin()),
    },
  );

  @override
  Widget build(BuildContext context) {
    _tabFor(_selectedIndex);
    return Scaffold(
      appBar: AppBar(title: const Text(applicationName)),
      drawer: const AppDrawer(),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          for (var index = 0; index < 3; index++)
            _tabs[index] ?? const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
            _tabFor(index);
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.space_dashboard_outlined),
            selectedIcon: Icon(Icons.space_dashboard),
            label: 'Przegląd',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Użytkownicy',
          ),
          NavigationDestination(
            icon: Icon(Icons.perm_media_outlined),
            selectedIcon: Icon(Icons.perm_media),
            label: 'Media',
          ),
        ],
      ),
    );
  }
}
