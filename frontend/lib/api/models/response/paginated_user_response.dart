import 'package:boundingbox/api/models/response/user_response.dart';
import 'package:json_annotation/json_annotation.dart';

part 'paginated_user_response.g.dart';

@JsonSerializable()
class PaginatedUserResponse {
  final List<UserResponse> items;
  final int totalCount;
  final int currentPage;
  final int totalPages;

  PaginatedUserResponse({
    required this.items,
    required this.totalCount,
    required this.currentPage,
    required this.totalPages,
  });

  factory PaginatedUserResponse.fromJson(Map<String, dynamic> json) =>
      _$PaginatedUserResponseFromJson(json);
  Map<String, dynamic> toJson() => _$PaginatedUserResponseToJson(this);
}
