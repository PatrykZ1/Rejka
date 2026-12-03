import 'package:boundingbox/models/user_status.dart';

class UserFilter {
  final UserSortingType sorting;
  final bool sortingDescending;
  final String? searchUsername;
  final String? email;
  final UserStatus? state;
  final DateTime? createdFrom;
  final DateTime? createdTo;

  const UserFilter({
    this.sorting = UserSortingType.username,
    this.sortingDescending = false,
    this.searchUsername,
    this.email,
    this.state,
    this.createdFrom,
    this.createdTo,
  });
}

enum UserSortingType {
  username,
  email,
  createdAt,
  deletedAt;

  static UserSortingType fromString(String value) {
    final Map<String, UserSortingType> map = {
      "USERNAME": username,
      "EMAIL": email,
      "CREATED_AT": createdAt,
      "DELETED_AT": deletedAt,
    };

    return map[value] ?? UserSortingType.username;
  }

  @override
  String toString() {
    final Map<UserSortingType, String> map = {
      username: "USERNAME",
      email: "EMAIL",
      createdAt: "CREATED_AT",
      deletedAt: "DELETED_AT",
    };
    return map[this] ?? "USERNAME";
  }

  toDisplayString() {
    final Map<UserSortingType, String> map = {
      username: "Nazwa użytkownika",
      email: "Email",
      createdAt: "Data utworzenia konta",
      deletedAt: "Data usunięcia konta",
    };
    return map[this] ?? "Nazwa użytkownika";
  }
}
