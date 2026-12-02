import 'package:boundingbox/api/api_admin.dart';
import 'package:boundingbox/constants.dart';
import 'package:boundingbox/models/user.dart';
import 'package:boundingbox/models/user_status.dart';
import 'package:boundingbox/widgets/snackbars.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

class AdminUserDetailScreen extends StatefulWidget {
  final int userId;

  const AdminUserDetailScreen({super.key, required this.userId});

  @override
  State<AdminUserDetailScreen> createState() => _UserDetailScreenState();
}

class _UserDetailScreenState extends State<AdminUserDetailScreen> {
  late Future<User?> _userFuture;
  final _api = ApiAdmin();

  @override
  void initState() {
    super.initState();
    _userFuture = _fetchUser();
  }

  Future<User?> _fetchUser() async {
    final response = await _api.getUser(widget.userId);
    if (response == null) {
      return null;
    }

    return User.fromResponse(response);
  }

  Future<void> _changeState(
    BuildContext context,
    User user,
    UserStatus status,
  ) async {
    try {
      await _api.updateUserState(user.id, status);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarInfo(
            'Zmieniono status użytkownika ${user.username} na ${status.toString()}.',
          ),
        );
        setState(() {
          _userFuture = _fetchUser();
        });
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(snackBarError('Błąd zmiany statusu użytkownika.'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(applicationName)),
      body: FutureBuilder<User?>(
        future: _userFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 48, color: Colors.red),
                  const SizedBox(height: 12),
                  const Text('Błąd przy wczytywaniu danych.'),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _userFuture = _fetchUser();
                      });
                    },
                    child: const Text('Spróbuj ponownie'),
                  ),
                ],
              ),
            );
          }

          if (!snapshot.hasData) {
            return const Center(child: Text('Nie znaleziono użytkownika.'));
          }

          if (snapshot.data == null) {
            return const Center(
              child: Text('Szukany użytkownik nie istnieje.'),
            );
          }

          return _buildUserDetails(context, snapshot.data!);
        },
      ),
    );
  }

  Widget _buildUserDetails(BuildContext context, User user) {
    final theme = Theme.of(context);
    final formatter = DateFormat.yMMMMd('pl_PL').add_Hms();

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraint) {
              return Icon(Icons.person, size: constraint.biggest.width);
            },
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoTile('Nazwa', Text(user.username)),
                _buildInfoTile('Email', Text(user.email)),
                _buildInfoTile('Stan', Text(user.state.toString())),
                _buildInfoTile('ID', Text(user.id.toString())),
                _buildInfoTile(
                  'Konto założono dnia',
                  Text(formatter.format(user.createdAt)),
                ),
                if (user.state == UserStatus.deleted && user.deletedAt != null)
                  _buildInfoTile(
                    'Konto usunięto dnia',
                    Text(formatter.format(user.deletedAt!)),
                  ),

                const SizedBox(height: 24),
                if (user.state != UserStatus.deleted) ...[
                  Text(
                    'Zarządzanie użytkownikiem',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () =>
                              _showChangeStatusDialog(context, user),
                          icon: Icon(Icons.edit),
                          label: Text('Zmień status użytkownika'),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () =>
                              _changeState(context, user, UserStatus.deleted),
                          icon: Icon(Icons.delete),
                          label: Text('Usuń użytkownika'),
                          style: ButtonStyle(
                            foregroundColor: WidgetStatePropertyAll(Colors.red),
                            overlayColor: WidgetStatePropertyAll(Colors.red),
                            shadowColor: WidgetStatePropertyAll(Colors.red),
                            surfaceTintColor: WidgetStatePropertyAll(
                              Colors.red,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoTile(String title, Widget widget) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: widget,
    );
  }

  void _showChangeStatusDialog(BuildContext context, User user) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Zmień status użytkownika'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: UserStatus.values.length,
              itemBuilder: (context, index) {
                final status = UserStatus.values[index];
                final isCurrent = user.state == status;

                return ListTile(
                  title: Text(status.toString()),
                  trailing: isCurrent
                      ? const Icon(Icons.check, color: Colors.green)
                      : null,
                  onTap: () async {
                    if (!isCurrent) {
                      await _changeState(context, user, status);
                    }
                    if (context.mounted) {
                      Navigator.of(dialogContext).pop();
                    }
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Anuluj'),
            ),
          ],
        );
      },
    );
  }
}
