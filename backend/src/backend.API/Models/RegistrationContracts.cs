using backend.API.Models;

namespace backend.API.Models;

public sealed record RegistrationItemResponse(
    string Number,
    IReadOnlyList<MediaItemResponse> Videos,
    IReadOnlyList<LocationPointResponse> Locations,
    IReadOnlyList<DateTimeOffset> RecordedAt,
    IReadOnlyList<RegistrationRatingResponse> Ratings);

public sealed record LocationPointResponse(
    decimal Latitude,
    decimal Longitude);

public sealed record PaginatedRegistrationResponse(
    IReadOnlyList<RegistrationItemResponse> Items,
    int TotalCount,
    int CurrentPage,
    int TotalPages);
