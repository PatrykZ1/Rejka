import 'package:boundingbox/api/api_admin.dart';
import 'package:boundingbox/constants.dart';
import 'package:boundingbox/screens/admin_media_tab.dart';
import 'package:boundingbox/screens/admin_stats_screen.dart';
import 'package:boundingbox/screens/admin_user_list_screen.dart';
import 'package:boundingbox/screens/media_list_screen.dart';
import 'package:boundingbox/widgets/drawer.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final List<IconData> _icons = [
    Icons.query_stats,
    Icons.people,
    Icons.perm_media,
  ];

  final List<String> _adminPages = [
    '/admin/stats',
    '/admin/users',
    '/admin/media/contents',
  ];

  final List<String> _titles = ['Statystyki', 'Użytkownicy', 'Media'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text(applicationName)),
      drawer: const AppDrawer(),
      body: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(height: 32),
            const Icon(Icons.admin_panel_settings, size: 96),
            const SizedBox(height: 8),
            Text(
              'Wybierz panel administratorski',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 32),
            Expanded(
              child: ListView.builder(
                itemCount: 3,
                itemBuilder: (context, index) {
                  return ListTile(
                    leading: Icon(_icons[index]),
                    onTap: () {
                      context.push(_adminPages[index]);
                    },
                    title: Text(_titles[index]),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
