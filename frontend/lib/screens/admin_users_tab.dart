import 'package:boundingbox/api/api_admin.dart';
import 'package:boundingbox/models/admin_data.dart';
import 'package:boundingbox/widgets/admin_controls.dart';
import 'package:flutter/material.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _api = ApiAdmin();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  late Future<AdminUserPage> _future;
  DateTime? _createdFrom;
  DateTime? _createdTo;
  String _stateFilter = 'ALL';
  String _sorting = 'USERNAME';
  bool _sortingDescending = false;
  int _page = 1;

  @override
  void initState() {
    super.initState();
    _future = _fetchUsers();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<AdminUserPage> _fetchUsers() => _api.getUsers(
    page: _page,
    searchUsername: _trimmedOrNull(_usernameController.text),
    email: _trimmedOrNull(_emailController.text),
    state: _stateFilter == 'ALL' ? null : _stateFilter,
    sorting: _sorting,
    sortingDescending: _sortingDescending,
    createdFrom: _createdFrom,
    createdTo: _endOfDay(_createdTo),
  );

  void _reload({int page = 1}) {
    setState(() {
      _page = page;
      _future = _fetchUsers();
    });
  }

  void _applyFilters() {
    if (_createdFrom != null &&
        _createdTo != null &&
        _createdFrom!.isAfter(_createdTo!)) {
      _showMessage('Data początkowa nie może być późniejsza od końcowej.');
      return;
    }
    _reload();
  }

  Future<void> _openUser(AdminUser user) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (context) => Center()//_AdminUserDetailsDialog(userId: user.id),
    );
    if (changed == true && mounted) _reload(page: _page);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AdminUserPage>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return AdminLoadError(
            error: snapshot.error!,
            onRetry: () => _reload(page: _page),
          );
        }
        if (!snapshot.hasData) {
          return AdminLoadError(
            error: StateError('Brak listy użytkowników.'),
            onRetry: () => _reload(page: _page),
          );
        }

        final data = snapshot.data!;
        return RefreshIndicator(
          onRefresh: () async {
            _reload(page: _page);
            await _future;
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(12),
            children: [
              _buildFilters(),
              if (data.items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: Text('Nie znaleziono użytkowników.')),
                )
              else
                for (final user in data.items) _buildUserTile(user),
              AdminPaginationBar(
                page: _page,
                totalPages: data.totalPages,
                totalCount: data.totalCount,
                onPageChanged: (page) => _reload(page: page),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFilters() {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        leading: const Icon(Icons.filter_list),
        title: const Text('Filtry i sortowanie'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          TextField(
            controller: _usernameController,
            maxLength: 64,
            buildCounter: hideAdminCounter,
            decoration: const InputDecoration(
              labelText: 'Nazwa użytkownika',
              prefixIcon: Icon(Icons.person_search),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _emailController,
            maxLength: 255,
            buildCounter: hideAdminCounter,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Adres e-mail',
              prefixIcon: Icon(Icons.alternate_email),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _stateFilter,
            decoration: const InputDecoration(labelText: 'Stan konta'),
            items: const [
              DropdownMenuItem(value: 'ALL', child: Text('Wszystkie stany')),
              DropdownMenuItem(value: 'ACTIVE', child: Text('Aktywny')),
              DropdownMenuItem(value: 'ADMIN', child: Text('Administrator')),
              DropdownMenuItem(value: 'BLOCKED', child: Text('Zablokowany')),
              DropdownMenuItem(value: 'DELETED', child: Text('Usunięty')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _stateFilter = value);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _sorting,
            decoration: const InputDecoration(labelText: 'Sortuj według'),
            items: const [
              DropdownMenuItem(value: 'USERNAME', child: Text('Nazwa')),
              DropdownMenuItem(value: 'EMAIL', child: Text('E-mail')),
              DropdownMenuItem(
                value: 'CREATED_AT',
                child: Text('Data utworzenia'),
              ),
              DropdownMenuItem(
                value: 'DELETED_AT',
                child: Text('Data usunięcia'),
              ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _sorting = value);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Sortowanie malejące'),
            value: _sortingDescending,
            onChanged: (value) => setState(() => _sortingDescending = value),
          ),
          Row(
            children: [
              Expanded(
                child: AdminDatePickerField(
                  label: 'Utworzono od',
                  value: _createdFrom,
                  onChanged: (value) => setState(() => _createdFrom = value),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AdminDatePickerField(
                  label: 'Utworzono do',
                  value: _createdTo,
                  onChanged: (value) => setState(() => _createdTo = value),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              TextButton(
                onPressed: _clearFilters,
                child: const Text('Wyczyść'),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: _applyFilters,
                icon: const Icon(Icons.search),
                label: const Text('Szukaj'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildUserTile(AdminUser user) => Card(
    child: ListTile(
      leading: CircleAvatar(
        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
        child: Text(user.username.characters.first.toUpperCase()),
      ),
      title: Text(user.username, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(user.email, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            Text('Utworzono: ${formatAdminDate(user.createdAt)}'),
          ],
        ),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _openUser(user),
    ),
  );

  void _clearFilters() {
    _usernameController.clear();
    _emailController.clear();
    setState(() {
      _stateFilter = 'ALL';
      _sorting = 'USERNAME';
      _sortingDescending = false;
      _createdFrom = null;
      _createdTo = null;
    });
    _reload();
  }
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
