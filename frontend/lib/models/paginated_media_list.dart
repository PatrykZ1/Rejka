import 'package:boundingbox/api/models/response/paginated_media_response.dart';

import 'media_item.dart';

class PaginatedMediaList {
  final List<MediaItem> items;
  final int page;
  final int total;
  final int totalPages;

  PaginatedMediaList({
    required this.items,
    required this.page,
    required this.total,
    required this.totalPages,
  });
  PaginatedMediaList.fromResponse(PaginatedMediaResponse response)
    : items = response.items.map((e) => MediaItem.fromResponse(e)).toList(),
      page = response.page,
      total = response.total,
      totalPages = response.totalPages;
}
