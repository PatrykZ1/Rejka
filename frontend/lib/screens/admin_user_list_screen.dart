import 'package:boundingbox/api/api_admin.dart';
import 'package:boundingbox/constants.dart';
import 'package:boundingbox/models/admin_data.dart';
import 'package:boundingbox/models/paginated_user_list.dart';
import 'package:boundingbox/models/user.dart';
import 'package:boundingbox/models/user_filter.dart';
import 'package:boundingbox/widgets/admin_controls.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class AdminUserListScreen extends StatefulWidget {
  const AdminUserListScreen({super.key});

  @override
  State<AdminUserListScreen> createState() => _AdminUserListScreenState();
}

class _AdminUserListScreenState extends State<AdminUserListScreen> {
  final _api = ApiAdmin();
  late Future<PaginatedUserList?> _future;

  int currentPage = 0;

  @override
  void initState() {
    super.initState();
    _future = _fetchUsers();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<PaginatedUserList?> _fetchUsers() async {
    final response = await _api.getPagedUsers(
      page: currentPage + 1,
      filter: UserFilter(),
    );
    if (response == null) {
      return null;
    }
    final userList = PaginatedUserList.fromResponse(response);
    return userList;
  }

  void _goToPage(int page) {
    setState(() {
      currentPage = page;
      _future = _fetchUsers();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(applicationName)),
      body: FutureBuilder<PaginatedUserList?>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 48),
                  const SizedBox(height: 12),
                  Text(
                    'Błąd przy wczytywaniu listy użytkowników: ${snapshot.error.toString()}',
                    textAlign: TextAlign.center,
                    softWrap: true,
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _future = _fetchUsers();
                      });
                    },
                    child: const Text('Spróbuj ponownie'),
                  ),
                ],
              ),
            );
          }

          if (snapshot.data == null) {
            return const Center(child: Text('Nie wczytano użytkowników.'));
          }

          return _buildUserList(context, snapshot.data!);
        },
      ),
    );
  }

  Widget _buildUserList(BuildContext context, PaginatedUserList list) {
    final theme = Theme.of(context);
    final userCount = list.users.length + 2;

    return RefreshIndicator(
      onRefresh: () async {
        setState(() {
          _future = _fetchUsers();
        });
      },
      child: ListView.builder(
        itemCount: userCount,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Text('Użytkownicy', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            onPressed: _showFilterDialog,
                            icon: const Icon(Icons.filter_list),
                            label: const Text('Filtry'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }

          if (index == userCount - 1) {
            return (list.users.isNotEmpty)
                ? _buildPaginationBar(list)
                : _emptyUsers();
          }

          final user = list.users[index - 1];
          return _buildUserTile(context, user);
        },
      ),
    );
  }

  Widget _emptyUsers() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(height: 48),
          Icon(Icons.image, size: 48, color: Colors.grey),
          SizedBox(height: 8),
          Text(
            'Brak użytkowników w systemie.',
            textAlign: TextAlign.center,
            softWrap: true,
          ),
        ],
      ),
    );
  }

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Filtry'),
        content: const Text('filtry'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Gotowe'),
          ),
        ],
      ),
    );
  }

  Widget _buildUserTile(BuildContext context, User user) {
    return ListTile(
      leading: SizedBox(width: 64, height: 64, child: Icon(Icons.person)),
      onTap: () {
        context
            .push('/admin/users/${user.id}')
            .then(
              (_) => setState(() {
                _future = _fetchUsers();
              }),
            );
      },
      title: Text(user.username, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Row(
        children: [
          Expanded(
            child: Text(
              user.email,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 16),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 100),
            child: Text('ID: ${user.id}'),
          ),
        ],
      ),
    );
  }

  Widget _buildPaginationBar(PaginatedUserList data) {
    final totalPages = data.totalPages < 1 ? 1 : data.totalPages;
    final hasPrev = currentPage > 0;
    final hasNext = currentPage < totalPages - 1;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: 'Pierwsza strona',
            onPressed: hasPrev ? () => _goToPage(0) : null,
            icon: const Icon(Icons.first_page),
          ),
          IconButton(
            tooltip: 'Poprzednia strona',
            onPressed: hasPrev ? () => _goToPage(currentPage - 1) : null,
            icon: const Icon(Icons.chevron_left),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text('Strona ${currentPage + 1} z $totalPages'),
          ),
          IconButton(
            tooltip: 'Następna strona',
            onPressed: hasNext ? () => _goToPage(currentPage + 1) : null,
            icon: const Icon(Icons.chevron_right),
          ),
          IconButton(
            tooltip: 'Ostatnia strona',
            onPressed: hasNext ? () => _goToPage(totalPages - 1) : null,
            icon: const Icon(Icons.last_page),
          ),
        ],
      ),
    );
  }

  // Widget _buildFilters() {
  //   return Card(
  //     margin: const EdgeInsets.only(bottom: 12),
  //     child: ExpansionTile(
  //       leading: const Icon(Icons.filter_list),
  //       title: const Text('Filtry i sortowanie'),
  //       childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
  //       children: [
  //         TextField(
  //           controller: _usernameController,
  //           maxLength: 64,
  //           buildCounter: hideAdminCounter,
  //           decoration: const InputDecoration(
  //             labelText: 'Nazwa użytkownika',
  //             prefixIcon: Icon(Icons.person_search),
  //           ),
  //         ),
  //         const SizedBox(height: 8),
  //         TextField(
  //           controller: _emailController,
  //           maxLength: 255,
  //           buildCounter: hideAdminCounter,
  //           keyboardType: TextInputType.emailAddress,
  //           decoration: const InputDecoration(
  //             labelText: 'Adres e-mail',
  //             prefixIcon: Icon(Icons.alternate_email),
  //           ),
  //         ),
  //         const SizedBox(height: 12),
  //         DropdownButtonFormField<String>(
  //           initialValue: _stateFilter,
  //           decoration: const InputDecoration(labelText: 'Stan konta'),
  //           items: const [
  //             DropdownMenuItem(value: 'ALL', child: Text('Wszystkie stany')),
  //             DropdownMenuItem(value: 'ACTIVE', child: Text('Aktywny')),
  //             DropdownMenuItem(value: 'ADMIN', child: Text('Administrator')),
  //             DropdownMenuItem(value: 'BLOCKED', child: Text('Zablokowany')),
  //             DropdownMenuItem(value: 'DELETED', child: Text('Usunięty')),
  //           ],
  //           onChanged: (value) {
  //             if (value != null) setState(() => _stateFilter = value);
  //           },
  //         ),
  //         const SizedBox(height: 12),
  //         DropdownButtonFormField<String>(
  //           initialValue: _sorting,
  //           decoration: const InputDecoration(labelText: 'Sortuj według'),
  //           items: const [
  //             DropdownMenuItem(value: 'USERNAME', child: Text('Nazwa')),
  //             DropdownMenuItem(value: 'EMAIL', child: Text('E-mail')),
  //             DropdownMenuItem(
  //               value: 'CREATED_AT',
  //               child: Text('Data utworzenia'),
  //             ),
  //             DropdownMenuItem(
  //               value: 'DELETED_AT',
  //               child: Text('Data usunięcia'),
  //             ),
  //           ],
  //           onChanged: (value) {
  //             if (value != null) setState(() => _sorting = value);
  //           },
  //         ),
  //         SwitchListTile(
  //           contentPadding: EdgeInsets.zero,
  //           title: const Text('Sortowanie malejące'),
  //           value: _sortingDescending,
  //           onChanged: (value) => setState(() => _sortingDescending = value),
  //         ),
  //         Row(
  //           children: [
  //             Expanded(
  //               child: AdminDatePickerField(
  //                 label: 'Utworzono od',
  //                 value: _createdFrom,
  //                 onChanged: (value) => setState(() => _createdFrom = value),
  //               ),
  //             ),
  //             const SizedBox(width: 8),
  //             Expanded(
  //               child: AdminDatePickerField(
  //                 label: 'Utworzono do',
  //                 value: _createdTo,
  //                 onChanged: (value) => setState(() => _createdTo = value),
  //               ),
  //             ),
  //           ],
  //         ),
  //         const SizedBox(height: 12),
  //         Row(
  //           children: [
  //             TextButton(
  //               onPressed: _clearFilters,
  //               child: const Text('Wyczyść'),
  //             ),
  //             const Spacer(),
  //             FilledButton.icon(
  //               onPressed: _applyFilters,
  //               icon: const Icon(Icons.search),
  //               label: const Text('Szukaj'),
  //             ),
  //           ],
  //         ),
  //       ],
  //     ),
  //   );
  // }
}

// class _AdminUserDetailsDialog extends StatefulWidget {
//   const _AdminUserDetailsDialog({required this.userId});
//
//   final int userId;
//
//   @override
//   State<_AdminUserDetailsDialog> createState() =>
//       _AdminUserDetailsDialogState();
// }
//
// class _AdminUserDetailsDialogState extends State<_AdminUserDetailsDialog> {
//   final _api = ApiAdmin();
//   late final Future<AdminUser> _future = _api.getUser(widget.userId);
//   String? _newState;
//   bool _saving = false;
//
//   @override
//   Widget build(BuildContext context) {
//     return AlertDialog(
//       title: const Text('Szczegóły użytkownika'),
//       content: FutureBuilder<AdminUser>(
//         future: _future,
//         builder: (context, snapshot) {
//           if (snapshot.connectionState == ConnectionState.waiting) {
//             return const SizedBox(
//               height: 100,
//               child: Center(child: CircularProgressIndicator()),
//             );
//           }
//           if (snapshot.hasError) {
//             return Text(snapshot.error.toString());
//           }
//           if (!snapshot.hasData) {
//             return const Text('Nie znaleziono użytkownika.');
//           }
//           return _buildDetails(snapshot.data!);
//         },
//       ),
//       actions: [
//         TextButton(
//           onPressed: _saving ? null : () => Navigator.pop(context, false),
//           child: const Text('Zamknij'),
//         ),
//       ],
//     );
//   }
//
//   Widget _buildDetails(AdminUser user) {
//     final availableStates = switch (user.state.toUpperCase()) {
//       'ACTIVE' => const ['ADMIN', 'BLOCKED', 'DELETED'],
//       'ADMIN' => const ['ACTIVE', 'DELETED'],
//       'BLOCKED' => const ['ACTIVE', 'DELETED'],
//       _ => const <String>[],
//     };
//
//     return Column(
//       mainAxisSize: MainAxisSize.min,
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Text(user.username, style: Theme.of(context).textTheme.titleLarge),
//         const SizedBox(height: 8),
//         SelectableText(user.email),
//         const SizedBox(height: 8),
//         Text('ID: ${user.id}'),
//         Text('Utworzono: ${formatAdminDate(user.createdAt)}'),
//         if (user.deletedAt != null)
//           Text('Usunięto: ${formatAdminDate(user.deletedAt)}'),
//         const SizedBox(height: 8),
//         AdminStateChip(state: user.state),
//         if (availableStates.isNotEmpty) ...[
//           const SizedBox(height: 12),
//           DropdownButtonFormField<String>(
//             initialValue: _newState,
//             decoration: const InputDecoration(labelText: 'Zmień stan konta'),
//             items: [
//               for (final state in availableStates)
//                 DropdownMenuItem(value: state, child: Text(_stateLabel(state))),
//             ],
//             onChanged: _saving
//                 ? null
//                 : (value) => setState(() => _newState = value),
//           ),
//           const SizedBox(height: 8),
//           SizedBox(
//             width: double.infinity,
//             child: FilledButton(
//               onPressed: _newState == null || _saving
//                   ? null
//                   : () => _saveState(user.id),
//               child: _saving
//                   ? const SizedBox(
//                       width: 18,
//                       height: 18,
//                       child: CircularProgressIndicator(strokeWidth: 2),
//                     )
//                   : const Text('Zapisz zmianę'),
//             ),
//           ),
//         ] else
//           const Padding(
//             padding: EdgeInsets.only(top: 8),
//             child: Text('Stan usunięty jest nieodwracalny.'),
//           ),
//       ],
//     );
//   }
//
//   Future<void> _saveState(int userId) async {
//     final targetState = _newState;
//     if (targetState == null) return;
//     if (targetState == 'DELETED' || targetState == 'ADMIN') {
//       final isDeletion = targetState == 'DELETED';
//       final confirmed = await showDialog<bool>(
//         context: context,
//         builder: (context) => AlertDialog(
//           title: Text(
//             isDeletion ? 'Usunąć konto?' : 'Nadać uprawnienia admina?',
//           ),
//           content: Text(
//             isDeletion
//                 ? 'Usunięcie jest nieodwracalne. Użytkownik utraci dostęp do konta.'
//                 : 'Użytkownik otrzyma dostęp do funkcji administracyjnych.',
//           ),
//           actions: [
//             TextButton(
//               onPressed: () => Navigator.pop(context, false),
//               child: const Text('Anuluj'),
//             ),
//             FilledButton(
//               onPressed: () => Navigator.pop(context, true),
//               child: Text(isDeletion ? 'Usuń konto' : 'Nadaj uprawnienia'),
//             ),
//           ],
//         ),
//       );
//       if (confirmed != true || !mounted) {
//         return;
//       }
//     }
//
//     setState(() => _saving = true);
//     try {
//       await _api.updateUserState(userId, targetState);
//       if (mounted) Navigator.pop(context, true);
//     } catch (error) {
//       if (!mounted) return;
//       setState(() => _saving = false);
//       ScaffoldMessenger.of(
//         context,
//       ).showSnackBar(SnackBar(content: Text(error.toString())));
//     }
//   }
// }

String _stateLabel(String state) => switch (state) {
  'ACTIVE' => 'Aktywny',
  'ADMIN' => 'Administrator',
  'BLOCKED' => 'Zablokowany',
  'DELETED' => 'Usunięty',
  _ => state,
};

DateTime? _endOfDay(DateTime? date) {
  if (date == null) return null;
  return DateTime(date.year, date.month, date.day, 23, 59, 59, 999, 999);
}

String? _trimmedOrNull(String value) {
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}
