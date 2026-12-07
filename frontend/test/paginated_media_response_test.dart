import 'package:boundingbox/api/models/response/paginated_media_response.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses the documented pagination field names', () {
    final response = PaginatedMediaResponse.fromJson({
      'items': [],
      'totalCount': 31,
      'currentPage': 2,
      'totalPages': 4,
    });

    expect(response.totalCount, 31);
    expect(response.currentPage, 2);
    expect(response.totalPages, 4);
  });
}
