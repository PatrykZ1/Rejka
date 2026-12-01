class AdminUser {
  const AdminUser({
    required this.id,
    required this.username,
    required this.email,
    required this.state,
    required this.createdAt,
    this.deletedAt,
  });

  final int id;
  final String username;
  final String email;
  final String state;
  final DateTime createdAt;
  final DateTime? deletedAt;

  factory AdminUser.fromJson(Map<String, dynamic> json) => AdminUser(
    id: json['id'] as int,
    username: json['username'] as String,
    email: json['email'] as String,
    state: json['state'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    deletedAt: json['deletedAt'] == null
        ? null
        : DateTime.parse(json['deletedAt'] as String),
  );
}

class AdminUserPage {
  const AdminUserPage({
    required this.items,
    required this.totalCount,
    required this.currentPage,
    required this.totalPages,
  });

  final List<AdminUser> items;
  final int totalCount;
  final int currentPage;
  final int totalPages;

  factory AdminUserPage.fromJson(Map<String, dynamic> json) => AdminUserPage(
    items: (json['items'] as List<dynamic>)
        .map((item) => AdminUser.fromJson(item as Map<String, dynamic>))
        .toList(),
    totalCount: json['totalCount'] as int,
    currentPage: json['currentPage'] as int,
    totalPages: json['totalPages'] as int,
  );
}

class AdminRating {
  const AdminRating({required this.registration, required this.rating});

  final String registration;
  final int rating;

  factory AdminRating.fromJson(Map<String, dynamic> json) => AdminRating(
    registration: json['registration'] as String,
    rating: json['rating'] as int,
  );
}

class AdminMedia {
  const AdminMedia({
    required this.id,
    required this.userId,
    required this.fileName,
    required this.comment,
    required this.registrations,
    required this.ratings,
    required this.analysisStatus,
    required this.uploadedAt,
    this.url,
    this.latitude,
    this.longitude,
    this.recordedAt,
  });

  final int id;
  final int userId;
  final String fileName;
  final String comment;
  final List<String> registrations;
  final List<AdminRating> ratings;
  final String analysisStatus;
  final DateTime uploadedAt;
  final String? url;
  final double? latitude;
  final double? longitude;
  final DateTime? recordedAt;

  factory AdminMedia.fromJson(Map<String, dynamic> json) => AdminMedia(
    id: json['id'] as int,
    userId: json['userId'] as int,
    fileName: json['fileName'] as String,
    comment: json['comment'] as String? ?? '',
    registrations: (json['registrations'] as List<dynamic>).cast<String>(),
    ratings: (json['ratings'] as List<dynamic>)
        .map((rating) => AdminRating.fromJson(rating as Map<String, dynamic>))
        .toList(),
    analysisStatus: json['analysisStatus'] as String,
    uploadedAt: DateTime.parse(json['uploadedAt'] as String),
    url: json['url'] as String?,
    latitude: (json['latitude'] as num?)?.toDouble(),
    longitude: (json['longitude'] as num?)?.toDouble(),
    recordedAt: json['recordedAt'] == null
        ? null
        : DateTime.parse(json['recordedAt'] as String),
  );
}

class AdminMediaPage {
  const AdminMediaPage({
    required this.items,
    required this.totalCount,
    required this.currentPage,
    required this.totalPages,
  });

  final List<AdminMedia> items;
  final int totalCount;
  final int currentPage;
  final int totalPages;

  factory AdminMediaPage.fromJson(Map<String, dynamic> json) => AdminMediaPage(
    items: (json['items'] as List<dynamic>)
        .map((item) => AdminMedia.fromJson(item as Map<String, dynamic>))
        .toList(),
    totalCount: json['totalCount'] as int,
    currentPage: json['currentPage'] as int,
    totalPages: json['totalPages'] as int,
  );
}

class AdminStatsExport {
  const AdminStatsExport({required this.fileUrl, required this.values});

  final String fileUrl;
  final Map<String, String> values;
}
