// import 'package:boundingbox/api/api_admin.dart';
// import 'package:boundingbox/models/admin_data.dart';
// import 'package:boundingbox/models/location_point.dart';
// import 'package:boundingbox/models/media_filter.dart';
// import 'package:boundingbox/models/paginated_media_list.dart';
// import 'package:boundingbox/widgets/admin_controls.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';
//
// class AdminMediaTab extends StatefulWidget {
//   const AdminMediaTab({super.key});
//
//   @override
//   State<AdminMediaTab> createState() => _AdminMediaTabState();
// }
//
// class _AdminMediaTabState extends State<AdminMediaTab> {
//   final _api = ApiAdmin();
//   final _titleController = TextEditingController();
//   final _usernameController = TextEditingController();
//   final _latitudeController = TextEditingController();
//   final _longitudeController = TextEditingController();
//   final _radiusController = TextEditingController(text: '5');
//   late Future<AdminMediaPage> _future;
//   DateTime? _recordedFrom;
//   DateTime? _recordedTo;
//   String _sorting = 'TITLE';
//   bool _sortingDescending = false;
//   int _page = 1;
//
//   @override
//   void initState() {
//     super.initState();
//     _future = _fetchMedia();
//   }
//
//   @override
//   void dispose() {
//     _titleController.dispose();
//     _usernameController.dispose();
//     _latitudeController.dispose();
//     _longitudeController.dispose();
//     _radiusController.dispose();
//     super.dispose();
//   }
//
//   Future<PaginatedMediaList?> _fetchMedia() async {
//     final latitudeText = _latitudeController.text.trim();
//     final longitudeText = _longitudeController.text.trim();
//     final response = await _api.getPagedMedia(
//       page: _page,
//       pageSize: 10,
//       filter: MediaFilter(
//         searchTitle: _trimmedOrNull(_titleController.text),
//         searchUsername: _trimmedOrNull(_usernameController.text),
//         locationPoint: (latitudeText.isEmpty || longitudeText.isEmpty)
//             ? null
//             : LocationPoint(
//                 latitude: double.parse(latitudeText),
//                 longitude: double.parse(longitudeText),
//               ),
//         radiusKm: double.parse(_radiusController.text.trim()),
//         recordedFrom: _recordedFrom,
//         recordedTo: _endOfDay(_recordedTo),
//         sorting: _sorting,
//         sortingDescending: _sortingDescending,
//       ),
//     );
//     if (response == null) return PaginatedMediaList.fromResponse(response);
//   }
//
//   void _reload({int page = 1}) {
//     setState(() {
//       _page = page;
//       _future = _fetchMedia();
//     });
//   }
//
//   void _applyFilters() {
//     final latitudeText = _latitudeController.text.trim();
//     final longitudeText = _longitudeController.text.trim();
//     final radius = double.tryParse(_radiusController.text.trim());
//     if (latitudeText.isNotEmpty != longitudeText.isNotEmpty) {
//       _showMessage('Podaj obie współrzędne albo pozostaw oba pola puste.');
//       return;
//     }
//     if (latitudeText.isNotEmpty) {
//       final latitude = double.tryParse(latitudeText);
//       final longitude = double.tryParse(longitudeText);
//       if (latitude == null ||
//           longitude == null ||
//           !latitude.isFinite ||
//           !longitude.isFinite ||
//           latitude < -90 ||
//           latitude > 90 ||
//           longitude < -180 ||
//           longitude > 180) {
//         _showMessage('Podaj prawidłowe współrzędne geograficzne.');
//         return;
//       }
//     }
//     if (radius == null || !radius.isFinite || radius <= 0) {
//       _showMessage('Promień wyszukiwania musi być większy od zera.');
//       return;
//     }
//     if (_recordedFrom != null &&
//         _recordedTo != null &&
//         _recordedFrom!.isAfter(_recordedTo!)) {
//       _showMessage('Data początkowa nie może być późniejsza od końcowej.');
//       return;
//     }
//     _reload();
//   }
//
//   Future<void> _openMedia(AdminMedia media) async {
//     await showDialog<void>(
//       context: context,
//       builder: (context) => _AdminMediaDetailsDialog(mediaId: media.id),
//     );
//   }
//
//   Future<void> _confirmDelete(AdminMedia media) async {
//     final confirmed = await showDialog<bool>(
//       context: context,
//       builder: (context) => AlertDialog(
//         title: const Text('Usunąć medium?'),
//         content: Text(
//           '„${media.fileName}” zostanie usunięte z biblioteki i nie będzie już dostępne dla właściciela.',
//         ),
//         actions: [
//           TextButton(
//             onPressed: () => Navigator.pop(context, false),
//             child: const Text('Anuluj'),
//           ),
//           FilledButton.icon(
//             onPressed: () => Navigator.pop(context, true),
//             icon: const Icon(Icons.delete_outline),
//             label: const Text('Usuń'),
//           ),
//         ],
//       ),
//     );
//     if (confirmed != true) return;
//
//     try {
//       await _api.deleteMedia(media.id);
//       if (!mounted) return;
//       _showMessage('Medium zostało usunięte.');
//       final result = await _future;
//       final nextPage = _page > 1 && result.items.length == 1
//           ? _page - 1
//           : _page;
//       _reload(page: nextPage);
//     } catch (error) {
//       if (!mounted) return;
//       _showMessage(error.toString());
//     }
//   }
//
//   void _showMessage(String message) {
//     ScaffoldMessenger.of(
//       context,
//     ).showSnackBar(SnackBar(content: Text(message)));
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return FutureBuilder<AdminMediaPage>(
//       future: _future,
//       builder: (context, snapshot) {
//         if (snapshot.connectionState == ConnectionState.waiting) {
//           return const Center(child: CircularProgressIndicator());
//         }
//         if (snapshot.hasError) {
//           return AdminLoadError(
//             error: snapshot.error!,
//             onRetry: () => _reload(page: _page),
//           );
//         }
//         if (!snapshot.hasData) {
//           return AdminLoadError(
//             error: StateError('Brak listy mediów.'),
//             onRetry: () => _reload(page: _page),
//           );
//         }
//
//         final data = snapshot.data!;
//         return RefreshIndicator(
//           onRefresh: () async {
//             _reload(page: _page);
//             await _future;
//           },
//           child: ListView(
//             physics: const AlwaysScrollableScrollPhysics(),
//             padding: const EdgeInsets.all(12),
//             children: [
//               _buildFilters(),
//               if (data.items.isEmpty)
//                 const Padding(
//                   padding: EdgeInsets.symmetric(vertical: 48),
//                   child: Center(child: Text('Nie znaleziono mediów.')),
//                 )
//               else
//                 for (final media in data.items) _buildMediaTile(media),
//               AdminPaginationBar(
//                 page: _page,
//                 totalPages: data.totalPages,
//                 totalCount: data.totalCount,
//                 onPageChanged: (page) => _reload(page: page),
//               ),
//             ],
//           ),
//         );
//       },
//     );
//   }
//
//   Widget _buildFilters() {
//     return Card(
//       margin: const EdgeInsets.only(bottom: 12),
//       child: ExpansionTile(
//         leading: const Icon(Icons.filter_list),
//         title: const Text('Filtry i sortowanie'),
//         childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
//         children: [
//           TextField(
//             controller: _titleController,
//             maxLength: 255,
//             buildCounter: hideAdminCounter,
//             decoration: const InputDecoration(
//               labelText: 'Nazwa pliku',
//               prefixIcon: Icon(Icons.search),
//             ),
//           ),
//           const SizedBox(height: 8),
//           TextField(
//             controller: _usernameController,
//             maxLength: 64,
//             buildCounter: hideAdminCounter,
//             decoration: const InputDecoration(
//               labelText: 'Właściciel — nazwa użytkownika',
//               prefixIcon: Icon(Icons.person_search),
//             ),
//           ),
//           const SizedBox(height: 12),
//           DropdownButtonFormField<String>(
//             initialValue: _sorting,
//             decoration: const InputDecoration(labelText: 'Sortuj według'),
//             items: const [
//               DropdownMenuItem(value: 'TITLE', child: Text('Nazwa pliku')),
//               DropdownMenuItem(
//                 value: 'RECORDED_AT',
//                 child: Text('Data nagrania'),
//               ),
//               DropdownMenuItem(value: 'RATING', child: Text('Ocena')),
//             ],
//             onChanged: (value) {
//               if (value != null) setState(() => _sorting = value);
//             },
//           ),
//           SwitchListTile(
//             contentPadding: EdgeInsets.zero,
//             title: const Text('Sortowanie malejące'),
//             value: _sortingDescending,
//             onChanged: (value) => setState(() => _sortingDescending = value),
//           ),
//           Row(
//             children: [
//               Expanded(
//                 child: AdminDatePickerField(
//                   label: 'Nagrano od',
//                   value: _recordedFrom,
//                   onChanged: (value) => setState(() => _recordedFrom = value),
//                 ),
//               ),
//               const SizedBox(width: 8),
//               Expanded(
//                 child: AdminDatePickerField(
//                   label: 'Nagrano do',
//                   value: _recordedTo,
//                   onChanged: (value) => setState(() => _recordedTo = value),
//                 ),
//               ),
//             ],
//           ),
//           const SizedBox(height: 8),
//           Row(
//             children: [
//               Expanded(
//                 child: TextField(
//                   controller: _latitudeController,
//                   keyboardType: const TextInputType.numberWithOptions(
//                     decimal: true,
//                     signed: true,
//                   ),
//                   decoration: const InputDecoration(
//                     labelText: 'Szerokość geogr.',
//                   ),
//                 ),
//               ),
//               const SizedBox(width: 8),
//               Expanded(
//                 child: TextField(
//                   controller: _longitudeController,
//                   keyboardType: const TextInputType.numberWithOptions(
//                     decimal: true,
//                     signed: true,
//                   ),
//                   decoration: const InputDecoration(
//                     labelText: 'Długość geogr.',
//                   ),
//                 ),
//               ),
//             ],
//           ),
//           const SizedBox(height: 8),
//           TextField(
//             controller: _radiusController,
//             keyboardType: const TextInputType.numberWithOptions(decimal: true),
//             decoration: const InputDecoration(
//               labelText: 'Promień lokalizacji (km)',
//             ),
//           ),
//           const SizedBox(height: 12),
//           Row(
//             children: [
//               TextButton(
//                 onPressed: _clearFilters,
//                 child: const Text('Wyczyść'),
//               ),
//               const Spacer(),
//               FilledButton.icon(
//                 onPressed: _applyFilters,
//                 icon: const Icon(Icons.search),
//                 label: const Text('Szukaj'),
//               ),
//             ],
//           ),
//         ],
//       ),
//     );
//   }
//
//   Widget _buildMediaTile(AdminMedia media) {
//     final averageRating = media.ratings.isEmpty
//         ? null
//         : media.ratings
//                   .map((rating) => rating.rating)
//                   .reduce((first, second) => first + second) /
//               media.ratings.length;
//     return Card(
//       child: ListTile(
//         onTap: () => _openMedia(media),
//         leading: CircleAvatar(
//           backgroundColor: Theme.of(context).colorScheme.primaryContainer,
//           child: Icon(
//             media.url == null ? Icons.image_not_supported : Icons.perm_media,
//           ),
//         ),
//         title: Text(
//           media.fileName,
//           maxLines: 1,
//           overflow: TextOverflow.ellipsis,
//         ),
//         subtitle: Padding(
//           padding: const EdgeInsets.only(top: 4),
//           child: Text(
//             'Właściciel #${media.userId} · ${media.analysisStatus}'
//             '${averageRating == null ? '' : ' · ★ ${averageRating.toStringAsFixed(1)}'}',
//           ),
//         ),
//         trailing: IconButton(
//           tooltip: 'Usuń medium',
//           onPressed: () => _confirmDelete(media),
//           icon: const Icon(Icons.delete_outline),
//         ),
//       ),
//     );
//   }
//
//   void _clearFilters() {
//     _titleController.clear();
//     _usernameController.clear();
//     _latitudeController.clear();
//     _longitudeController.clear();
//     _radiusController.text = '5';
//     setState(() {
//       _recordedFrom = null;
//       _recordedTo = null;
//       _sorting = 'TITLE';
//       _sortingDescending = false;
//     });
//     _reload();
//   }
// }
//
// class _AdminMediaDetailsDialog extends StatefulWidget {
//   const _AdminMediaDetailsDialog({required this.mediaId});
//
//   final int mediaId;
//
//   @override
//   State<_AdminMediaDetailsDialog> createState() =>
//       _AdminMediaDetailsDialogState();
// }
//
// class _AdminMediaDetailsDialogState extends State<_AdminMediaDetailsDialog> {
//   late final Future<AdminMedia> _future = ApiAdmin().getMediaById(
//     widget.mediaId,
//   );
//
//   @override
//   Widget build(BuildContext context) {
//     return AlertDialog(
//       title: const Text('Szczegóły medium'),
//       content: FutureBuilder<AdminMedia>(
//         future: _future,
//         builder: (context, snapshot) {
//           if (snapshot.connectionState == ConnectionState.waiting) {
//             return const SizedBox(
//               height: 100,
//               child: Center(child: CircularProgressIndicator()),
//             );
//           }
//           if (snapshot.hasError) return Text(snapshot.error.toString());
//           if (!snapshot.hasData) return const Text('Nie znaleziono medium.');
//           return _buildDetails(snapshot.data!);
//         },
//       ),
//       actions: [
//         TextButton(
//           onPressed: () => Navigator.pop(context),
//           child: const Text('Zamknij'),
//         ),
//       ],
//     );
//   }
//
//   Widget _buildDetails(AdminMedia media) {
//     final theme = Theme.of(context);
//     return SizedBox(
//       width: 440,
//       child: SingleChildScrollView(
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           mainAxisSize: MainAxisSize.min,
//           children: [
//             Text(media.fileName, style: theme.textTheme.titleLarge),
//             const SizedBox(height: 8),
//             Text('ID: ${media.id} · właściciel: #${media.userId}'),
//             Text('Analiza: ${media.analysisStatus}'),
//             Text('Wgrano: ${formatAdminDate(media.uploadedAt)}'),
//             if (media.recordedAt != null)
//               Text('Nagrano: ${formatAdminDate(media.recordedAt)}'),
//             if (media.latitude != null && media.longitude != null)
//               Text('Lokalizacja: ${media.latitude}, ${media.longitude}'),
//             if (media.comment.isNotEmpty) ...[
//               const SizedBox(height: 12),
//               const Text('Komentarz'),
//               Text(media.comment),
//             ],
//             const SizedBox(height: 12),
//             Text('Rejestracje (${media.registrations.length})'),
//             if (media.registrations.isEmpty)
//               const Text('Brak rejestracji')
//             else
//               Wrap(
//                 spacing: 8,
//                 children: [
//                   for (final registration in media.registrations)
//                     Chip(label: Text(registration)),
//                 ],
//               ),
//             if (media.ratings.isNotEmpty) ...[
//               const SizedBox(height: 8),
//               const Text('Oceny'),
//               for (final rating in media.ratings)
//                 Text('${rating.registration}: ${rating.rating}/10'),
//             ],
//             if (media.url != null) ...[
//               const SizedBox(height: 12),
//               SelectableText(
//                 media.url!,
//                 maxLines: 3,
//                 style: theme.textTheme.bodySmall,
//               ),
//               Align(
//                 alignment: Alignment.centerRight,
//                 child: TextButton.icon(
//                   onPressed: () async {
//                     await Clipboard.setData(ClipboardData(text: media.url!));
//                     if (!mounted) return;
//                     ScaffoldMessenger.of(context).showSnackBar(
//                       const SnackBar(
//                         content: Text('Skopiowano link do pliku.'),
//                       ),
//                     );
//                   },
//                   icon: const Icon(Icons.content_copy),
//                   label: const Text('Kopiuj link'),
//                 ),
//               ),
//             ],
//           ],
//         ),
//       ),
//     );
//   }
// }
//
// DateTime? _endOfDay(DateTime? date) {
//   if (date == null) return null;
//   return DateTime(date.year, date.month, date.day, 23, 59, 59, 999, 999);
// }
//
// String? _trimmedOrNull(String value) {
//   final trimmed = value.trim();
//   return trimmed.isEmpty ? null : trimmed;
// }
