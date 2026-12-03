import 'package:boundingbox/api/models/response/paginated_user_response.dart';
import 'package:boundingbox/models/user.dart';

class PaginatedUserList {
  final List<User> users;
  final int totalCount;
  final int currentPage;
  final int totalPages;

  PaginatedUserList({
    required this.users,
    required this.totalCount,
    required this.currentPage,
    required this.totalPages,
  });
  PaginatedUserList.fromResponse(PaginatedUserResponse response)
    : users = response.items.map((i) => User.fromResponse(i)).toList(),
      totalCount = response.totalCount,
      currentPage = response.currentPage,
      totalPages = response.totalPages;
}
