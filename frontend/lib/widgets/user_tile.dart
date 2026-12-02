import 'package:boundingbox/api/api_admin.dart';
import 'package:boundingbox/models/user.dart';
import 'package:flutter/material.dart';

class UserTile extends StatefulWidget {
  final String userId;

  const UserTile({super.key, required this.userId});

  @override
  State<UserTile> createState() => _UserTileState();
}

class _UserTileState extends State<UserTile> {
  late Future<User> _userFuture;

  @override
  void initState() {
    super.initState();
    _userFuture = ApiAdmin().getUser(widget.userId);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<User>(
      future: _userFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _userListTile('Ładowanie');
        }

        if (snapshot.hasError) {
          return _userListTile('Błąd: ${snapshot.error}');
        }

        if (!snapshot.hasData) {
          return _userListTile('Brak użytkownika');
        }

        final user = snapshot.data!;
        return _userListTile('ID: ${user.id}');
      },
    );
  }

  Widget _userListTile(String subtitle) {
    return ListTile(
      leading: SizedBox(
        width: 64,
        height: 64,
        child: Center(
          child: Icon(Icons.person),
        ),
      ),
      title: Text('Użytkownik'),
      subtitle: Text(subtitle),
    );
  }
}