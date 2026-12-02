import 'package:boundingbox/api/api_admin.dart';
import 'package:boundingbox/constants.dart';
import 'package:boundingbox/models/paginated_user_list.dart';
import 'package:boundingbox/models/user.dart';
import 'package:boundingbox/models/user_filter.dart';
import 'package:boundingbox/models/user_status.dart';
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
  UserFilter _filter = const UserFilter();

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
      filter: _filter,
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
            'Brak użytkowników.',
            textAlign: TextAlign.center,
            softWrap: true,
          ),
        ],
      ),
    );
  }

  void _showFilterDialog() {
    String? username = _filter.searchUsername;
    String? email = _filter.email;
    UserSortingType sorting = _filter.sorting;
    bool sortingDescending = _filter.sortingDescending;
    UserStatus? state = _filter.state;
    DateTime? createdFrom = _filter.createdFrom;
    DateTime? createdTo = _filter.createdTo;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Filtry'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      labelText: 'Nazwa użytkownika',
                    ),
                    controller: TextEditingController(text: username)
                      ..selection = TextSelection.collapsed(
                        offset: username?.length ?? 0,
                      ),
                    onChanged: (val) => username = val.isEmpty ? null : val,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    decoration: const InputDecoration(labelText: 'E-mail'),
                    controller: TextEditingController(text: email)
                      ..selection = TextSelection.collapsed(
                        offset: email?.length ?? 0,
                      ),
                    onChanged: (val) => email = val.isEmpty ? null : val,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<UserSortingType>(
                    initialValue: sorting,
                    decoration: const InputDecoration(
                      labelText: 'Sortuj według',
                    ),
                    items: UserSortingType.values.map((type) {
                      return DropdownMenuItem(
                        value: type,
                        child: Text(type.toDisplayString()),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => sorting = val);
                      }
                    },
                  ),
                  CheckboxListTile(
                    title: const Text('Sortowanie malejąco'),
                    value: sortingDescending,
                    onChanged: (val) {
                      setDialogState(() => sortingDescending = val ?? false);
                    },
                  ),
                  const Divider(height: 24),
                  const Text(
                    'Data utworzenia:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today),
                    label: Text(
                      createdFrom == null
                          ? 'Od: Dowolna'
                          : 'Od: ${createdFrom!.toLocal().toString().split(' ')[0]}',
                    ),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: createdFrom ?? DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) {
                        setDialogState(() => createdFrom = picked);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today),
                    label: Text(
                      createdTo == null
                          ? 'Do: Dowolna'
                          : 'Do: ${createdTo!.toLocal().toString().split(' ')[0]}',
                    ),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: createdTo ?? DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) {
                        setDialogState(() => createdTo = picked);
                      }
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  setState(() {
                    _filter = const UserFilter();
                    currentPage = 0;
                    _future = _fetchUsers();
                  });
                  Navigator.of(context).pop();
                },
                child: const Text(
                  'Wyczyść',
                  style: TextStyle(color: Colors.red),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Anuluj'),
              ),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    _filter = UserFilter(
                      sorting: sorting,
                      sortingDescending: sortingDescending,
                      searchUsername: username,
                      email: email,
                      state: state,
                      createdFrom: createdFrom,
                      createdTo: createdTo,
                    );
                    currentPage = 0;
                    _future = _fetchUsers();
                  });
                  Navigator.of(context).pop();
                },
                child: const Text('Zastosuj'),
              ),
            ],
          );
        },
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
}
