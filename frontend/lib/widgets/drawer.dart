import 'package:boundingbox/api/api_account.dart';
import 'package:boundingbox/api/api_core.dart';
import 'package:boundingbox/widgets/snackbars.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class AppDrawer extends StatefulWidget {
  const AppDrawer({super.key});

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  late final Future<bool> _isAdmin = ApiCore().isAdmin();

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: FutureBuilder<bool>(
        future: _isAdmin,
        builder: (context, snapshot) => ListView(
          padding: EdgeInsets.zero,
          children: [
            const DrawerHeader(
              decoration: BoxDecoration(color: Color(0xFF151B24)),
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Text(
                  'Rejka',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),

            ListTile(
              leading: const Icon(Icons.home_outlined),
              title: const Text('Strona główna'),
              onTap: () {
                Navigator.pop(context);
                context.go('/');
              },
            ),

            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Odczyt na żywo'),
              onTap: () {
                Navigator.pop(context);
                context.go('/detector');
              },
            ),

            ListTile(
              leading: const Icon(Icons.video_library_outlined),
              title: const Text('Twoje media'),
              onTap: () {
                Navigator.pop(context);
                context.go('/media/contents');
              },
            ),

            ListTile(
              leading: const Icon(Icons.directions_car_outlined),
              title: const Text('Rejestracje'),
              onTap: () {
                Navigator.pop(context);
                context.go('/registration/contents');
              },
            ),

            if (snapshot.data == true)
              ListTile(
                leading: const Icon(Icons.admin_panel_settings_outlined),
                title: const Text('Panel administratora'),
                onTap: () {
                  Navigator.pop(context);
                  context.go('/admin');
                },
              ),

            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Wyloguj się'),
              onTap: () async {
                try {
                  final api = ApiAccount();
                  await api.logout();

                  if (context.mounted) {
                    context.go('/login');
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(snackBarInfo('Wylogowano pomyślnie.'));
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(snackBarError('Błąd: ${e.toString()}'));
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
