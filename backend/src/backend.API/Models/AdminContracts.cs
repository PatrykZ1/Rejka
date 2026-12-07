using System.ComponentModel.DataAnnotations;

namespace backend.API.Models;

public sealed record AdminUserResponse(
    int Id,
    string Username,
    string Email,
    string State,
    DateTimeOffset CreatedAt,
    DateTimeOffset? DeletedAt);

public sealed record PaginatedUserResponse(
    IReadOnlyList<AdminUserResponse> Items,
    int TotalCount,
    int CurrentPage,
    int TotalPages);

public sealed record UserStateUpdateRequest
{
    [Required]
    public required string NewState { get; init; }
}

public sealed record PaginatedAdminMediaResponse(
    IReadOnlyList<MediaItemResponse> Items,
    int TotalCount,
    int CurrentPage,
    int TotalPages);

public sealed record AdminSystemStatsResponse(string StatsFileUrl);
