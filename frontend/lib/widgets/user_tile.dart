import 'package:boundingbox/models/user.dart';
import 'package:flutter/material.dart';

class UserTile extends StatelessWidget {
  final User user;
  const UserTile({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: SizedBox(
        width: 64,
        height: 64,
        child: Center(
          child: Icon(Icons.person),
        ),
      ),
      title: Text('Użytkownik'),
      subtitle: Text('ID: ${user.id}'),
      onTap: () {},
    );
  }
}