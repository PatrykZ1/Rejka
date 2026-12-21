import 'package:boundingbox/api/api_registration.dart';
import 'package:boundingbox/constants.dart';
import 'package:boundingbox/models/location_point.dart';
import 'package:boundingbox/models/paginated_registration_list.dart';
import 'package:boundingbox/models/registration_filter.dart';
import 'package:boundingbox/models/registration_item.dart';
import 'package:boundingbox/models/registration_rating.dart';
import 'package:boundingbox/widgets/drawer.dart';
import 'package:boundingbox/widgets/location_filter.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

class RegistrationListScreen extends StatefulWidget {
  const RegistrationListScreen({super.key});

  @override
  State<RegistrationListScreen> createState() => _RegistrationListScreenState();
}

class _RegistrationListScreenState extends State<RegistrationListScreen> {
  late Future<PaginatedRegistrationList?> _future;

  int totalCount = 1;
  int currentPage = 0;
  int totalPages = 1;
  RegistrationFilter _filter = RegistrationFilter();

  @override
  void initState() {
    super.initState();
    _future = _fetch();
  }

  Future<PaginatedRegistrationList?> _fetch() async {
    final response = await ApiRegistration().getPagedRegistrations(
      page: currentPage + 1,
      pageSize: 10,
      filter: _filter,
    );
    if (response == null) return null;
    return PaginatedRegistrationList.fromResponse(response);
  }

  void _goToPage(int page) {
    setState(() {
      currentPage = page;
      _future = _fetch();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(applicationName)),
      drawer: AppDrawer(),
      body: FutureBuilder<PaginatedRegistrationList?>(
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
                    'Błąd przy wczytywaniu listy rejestracji: ${snapshot.error.toString()}',
                    textAlign: TextAlign.center,
                    softWrap: true,
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () => setState(() => _future = _fetch()),
                    child: const Text('Spróbuj ponownie'),
                  ),
                ],
              ),
            );
          }

          if (snapshot.data == null) {
            return const Center(child: Text('Nie wczytano danych.'));
          }

          return _buildList(context, snapshot.data!);
        },
      ),
    );
  }

  Widget _buildList(BuildContext context, PaginatedRegistrationList list) {
    final theme = Theme.of(context);
    final itemCount = list.items.length + 2;

    return RefreshIndicator(
      onRefresh: () async {
        setState(() {
          _future = _fetch();
        });
      },
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: ListView.builder(
          itemCount: itemCount,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Text('Rejestracje', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: _showFilterDialog,
                        icon: const Icon(Icons.filter_list),
                        label: const Text('Filtry'),
                      ),
                    ),
                  ],
                ),
              );
            }

            if (index == itemCount - 1) return _buildPaginationBar(list);

            return _buildTile(list.items[index - 1]);
          },
        ),
      ),
    );
  }

  Widget _buildTile(RegistrationItem item) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: () {
        context.push('/registration/contents/${item.number}');
      },
      title: Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(width: 200, child: Text(item.number)),
      ),
      trailing: item.ratings.isNotEmpty
          ? Chip(
              avatar: const Icon(Icons.star, color: Colors.amber, size: 18),
              label: Text(
                (item.ratings
                            .reduce(
                              (a, b) => RegistrationRating(
                                registration: a.registration,
                                rating: a.rating + b.rating,
                              ),
                            )
                            .rating /
                        item.ratings.length.toDouble())
                    .toStringAsFixed(1),
              ),
            )
          : const Text('Brak oceny.', style: TextStyle(color: Colors.grey)),
    );
  }

  void _showFilterDialog() {
    String? searchNumber = _filter.searchNumber;
    RegistrationSortingType sorting = _filter.sorting;
    bool sortingDescending = _filter.sortingDescending;
    DateTime? recordedFrom = _filter.recordedFrom;
    DateTime? recordedTo = _filter.recordedTo;
    LocationPoint? locationPoint = _filter.locationPoint;
    double radiusKm = _filter.radiusKm;
    int? rating = _filter.rating;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Filtry rejestracji'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      labelText: 'Szukaj po numerze',
                    ),
                    controller: TextEditingController(text: searchNumber)
                      ..selection = TextSelection.collapsed(
                        offset: searchNumber?.length ?? 0,
                      ),
                    onChanged: (val) => searchNumber = val.isEmpty ? null : val,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<RegistrationSortingType>(
                    initialValue: sorting,
                    decoration: const InputDecoration(
                      labelText: 'Sortuj według',
                    ),
                    items: RegistrationSortingType.values.map((type) {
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
                    'Ocena:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Ocena:'),
                      Text(
                        rating == null ? 'Dowolna' : '$rating / 10',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Slider(
                    value: (rating ?? 1).toDouble(),
                    min: 1,
                    max: 10,
                    divisions: 9,
                    label: '${rating ?? 1}',
                    onChanged: (value) {
                      setDialogState(() => rating = value.round());
                    },
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () {
                        setDialogState(() => rating = null);
                      },
                      child: const Text('Wyczyść ocenę'),
                    ),
                  ),
                  const Divider(height: 24),
                  const Text(
                    'Data nagrania:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today),
                    label: Text(
                      recordedFrom == null
                          ? 'Od: Dowolna'
                          : 'Od: ${recordedFrom!.toLocal().toString().split(' ')[0]}',
                    ),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: recordedFrom ?? DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) {
                        setDialogState(() => recordedFrom = picked);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today),
                    label: Text(
                      recordedTo == null
                          ? 'Do: Dowolna'
                          : 'Do: ${recordedTo!.toLocal().toString().split(' ')[0]}',
                    ),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: recordedTo ?? DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) {
                        setDialogState(() => recordedTo = picked);
                      }
                    },
                  ),
                  const Divider(height: 24),
                  LocationFilter(
                    point: locationPoint == null
                        ? null
                        : LatLng(
                            locationPoint!.latitude,
                            locationPoint!.longitude,
                          ),
                    radiusKm: radiusKm,
                    onPointChanged: (p) => setDialogState(() {
                      locationPoint = p == null
                          ? null
                          : LocationPoint(
                              latitude: p.latitude,
                              longitude: p.longitude,
                            );
                    }),
                    onRadiusChanged: (r) => setDialogState(() => radiusKm = r),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  setState(() {
                    _filter = const RegistrationFilter();
                    currentPage = 0;
                    _future = _fetch();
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
                    _filter = RegistrationFilter(
                      sorting: sorting,
                      sortingDescending: sortingDescending,
                      searchNumber: searchNumber,
                      locationPoint: locationPoint,
                      radiusKm: radiusKm,
                      recordedFrom: recordedFrom,
                      recordedTo: recordedTo,
                      rating: rating,
                    );
                    currentPage = 0;
                    _future = _fetch();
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

  Widget _buildPaginationBar(PaginatedRegistrationList data) {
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
