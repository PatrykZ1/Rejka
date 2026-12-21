import 'package:boundingbox/api/api_admin.dart';
import 'package:boundingbox/constants.dart';
import 'package:boundingbox/models/location_point.dart';
import 'package:boundingbox/models/media_filter.dart';
import 'package:boundingbox/models/media_item.dart';
import 'package:boundingbox/models/paginated_media_list.dart';
import 'package:boundingbox/widgets/location_filter.dart';
import 'package:boundingbox/widgets/media_thumbnail.dart';
import 'package:flutter/material.dart';

import 'package:boundingbox/api/api_media.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

class MediaListScreen extends StatefulWidget {
  const MediaListScreen({super.key, required this.admin, this.drawer});

  final bool admin;
  final Widget? drawer;

  @override
  State<MediaListScreen> createState() => _MediaListScreenState();
}

class _MediaListScreenState extends State<MediaListScreen> {
  late Future<PaginatedMediaList?> _mediaListFuture;

  int totalCount = 1;
  int currentPage = 0;
  int totalPages = 1;
  MediaFilter _filter = MediaFilter();
  late IApiMedia _api;

  @override
  void initState() {
    super.initState();
    _api = widget.admin ? ApiAdmin() : ApiMedia();
    _mediaListFuture = _fetchMediaList();
  }

  Future<PaginatedMediaList?> _fetchMediaList() async {
    final response = await _api.getPagedMedia(
      page: currentPage + 1,
      pageSize: 10,
      filter: _filter,
    );
    if (response == null) {
      return null;
    }
    return PaginatedMediaList.fromResponse(response);
  }

  void _goToPage(int page) {
    setState(() {
      currentPage = page;
      _mediaListFuture = _fetchMediaList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(applicationName)),
      drawer: widget.drawer,
      body: FutureBuilder<PaginatedMediaList?>(
        future: _mediaListFuture,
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
                    'Błąd przy wczytywaniu listy plików: ${snapshot.error.toString()}',
                    textAlign: TextAlign.center,
                    softWrap: true,
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _mediaListFuture = _fetchMediaList();
                      });
                    },
                    child: const Text('Spróbuj ponownie'),
                  ),
                ],
              ),
            );
          }

          if (snapshot.data == null) {
            return const Center(child: Text('Nie wczytano danych.'));
          }

          return _buildMediaList(context, snapshot.data!);
        },
      ),
    );
  }

  Widget _buildMediaList(BuildContext context, PaginatedMediaList list) {
    final theme = Theme.of(context);
    final itemCount = list.items.length + 2;

    return RefreshIndicator(
      onRefresh: () async {
        setState(() {
          _mediaListFuture = _fetchMediaList();
        });
      },
      child: ListView.builder(
        itemCount: itemCount,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Text('Media', style: theme.textTheme.titleLarge),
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
                      if (!widget.admin)
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: OutlinedButton.icon(
                              onPressed: () => context
                                  .push('/media/upload')
                                  .then(
                                    (_) => setState(() {
                                      _mediaListFuture = _fetchMediaList();
                                    }),
                                  ),
                              icon: const Icon(Icons.add),
                              label: const Text('Dodaj plik'),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          }

          if (index == itemCount - 1) {
            return (list.items.isNotEmpty)
                ? _buildPaginationBar(list)
                : _emptyMedia();
          }

          final item = list.items[index - 1];
          return _buildMediaTile(context, item);
        },
      ),
    );
  }

  Widget _emptyMedia() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(height: 48),
          Icon(Icons.image, size: 48, color: Colors.grey),
          SizedBox(height: 8),
          Text(
            'Brak wgranych mediów.\nWgraj plik by pojawił się w bibliotece.',
            textAlign: TextAlign.center,
            softWrap: true,
          ),
        ],
      ),
    );
  }

  Widget _buildMediaTile(BuildContext context, MediaItem item) {
    final formatter = DateFormat.yMMMMd('pl_PL').add_Hms();
    return ListTile(
      leading: SizedBox(
        width: 64,
        height: 64,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: MediaThumbnail(url: item.url, fileName: item.fileName),
        ),
      ),
      onTap: () {
        context
            .push('${widget.admin ? '/admin' : ''}/media/contents/${item.id}')
            .then(
              (_) => setState(() {
                _mediaListFuture = _fetchMediaList();
              }),
            );
      },
      title: Text(item.fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        item.recordedAt != null ? formatter.format(item.recordedAt!) : '',
      ),
    );
  }

  void _showFilterDialog() {
    String? searchTitle = _filter.searchTitle;
    String? searchUsername = _filter.searchUsername;
    MediaSortingType sorting = _filter.sorting;
    bool sortingDescending = _filter.sortingDescending;
    DateTime? recordedFrom = _filter.recordedFrom;
    DateTime? recordedTo = _filter.recordedTo;
    LocationPoint? locationPoint = _filter.locationPoint;
    double radiusKm = _filter.radiusKm;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Filtry mediów'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      labelText: 'Szukaj po tytule',
                    ),
                    controller: TextEditingController(text: searchTitle)
                      ..selection = TextSelection.collapsed(
                        offset: searchTitle?.length ?? 0,
                      ),
                    onChanged: (val) => searchTitle = val.isEmpty ? null : val,
                  ),
                  if (widget.admin) ...[
                    const SizedBox(height: 12),
                    TextField(
                      decoration: const InputDecoration(
                        labelText: 'Nazwa użytkownika',
                      ),
                      controller: TextEditingController(text: searchUsername)
                        ..selection = TextSelection.collapsed(
                          offset: searchUsername?.length ?? 0,
                        ),
                      onChanged: (val) =>
                          searchUsername = val.isEmpty ? null : val,
                    ),
                  ],
                  const SizedBox(height: 16),
                  DropdownButtonFormField<MediaSortingType>(
                    initialValue: sorting,
                    decoration: const InputDecoration(
                      labelText: 'Sortuj według',
                    ),
                    items: MediaSortingType.values.map((type) {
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
                    _filter = const MediaFilter();
                    currentPage = 0;
                    _mediaListFuture = _fetchMediaList();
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
                    _filter = MediaFilter(
                      sorting: sorting,
                      sortingDescending: sortingDescending,
                      searchTitle: searchTitle,
                      searchUsername: searchUsername,
                      locationPoint: locationPoint,
                      radiusKm: radiusKm,
                      recordedFrom: recordedFrom,
                      recordedTo: recordedTo,
                    );
                    currentPage = 0;
                    _mediaListFuture = _fetchMediaList();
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

  Widget _buildPaginationBar(PaginatedMediaList data) {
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
