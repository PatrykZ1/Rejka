import 'package:boundingbox/models/user_status.dart';

class UserFilter {
  final String? sorting;
  final bool sortingDescending;
  final String? searchUsername;
  final String? email;
  final UserStatus? state;
  final DateTime? createdFrom;
  final DateTime? createdTo;

  const UserFilter({
    this.sorting,
    this.sortingDescending = false,
    this.searchUsername,
    this.email,
    this.state,
    this.createdFrom,
    this.createdTo,
  });
}
