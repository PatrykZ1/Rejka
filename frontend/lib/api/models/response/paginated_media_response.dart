import 'package:boundingbox/api/models/response/media_item_response.dart';
import 'package:json_annotation/json_annotation.dart';

part 'paginated_media_response.g.dart';

@JsonSerializable()
class PaginatedMediaResponse {
  final List<MediaItemResponse> items;
  final int page;
  final int total;
  final int totalPages;

  PaginatedMediaResponse({
    required this.items,
    required this.page,
    required this.total,
    required this.totalPages,
  });

  factory PaginatedMediaResponse.fromJson(Map<String, dynamic> json) =>
      _$PaginatedMediaResponseFromJson(json);
  Map<String, dynamic> toJson() => _$PaginatedMediaResponseToJson(this);
}
