using backend.Domain.Media;
using backend.Domain.Users;
using MediaFile = backend.Domain.Media.File;

namespace backend.Application.Interfaces.Admin;

public sealed record AdminUserQuery(
    int Page,
    int PageSize,
    string Sorting,
    bool SortingDescending,
    string? SearchUsername,
    string? Email,
    UserState? State,
    DateTimeOffset? CreatedFrom,
    DateTimeOffset? CreatedTo);

public sealed record AdminUserRecord(
    int Id,
    string Username,
    string Email,
    UserState State,
    DateTimeOffset CreatedAt,
    DateTimeOffset? DeletedAt);

public sealed record AdminUserPage(
    IReadOnlyList<AdminUserRecord> Items,
    int TotalCount);

public enum UpdateUserStateResult
{
    Updated,
    UserNotFound,
    InvalidTransition
}

public sealed record AdminMediaQuery(
    int Page,
    int PageSize,
    string Sorting,
    bool SortingDescending,
    string? SearchTitle,
    string? SearchUsername,
    decimal? Latitude,
    decimal? Longitude,
    double RadiusKm,
    DateTimeOffset? RecordedFrom,
    DateTimeOffset? RecordedTo);

public sealed record AdminMediaPage(
    IReadOnlyList<MediaFile> Items,
    int TotalCount);

public sealed record AdminMediaRating(
    string RegistrationNumber,
    int? Rating);

public sealed record AdminSystemStats(
    int TotalUsers,
    int ActiveUsers,
    int AdminUsers,
    int BlockedUsers,
    int DeletedUsers,
    int TotalMedia,
    int DeletedMedia,
    int NotRequestedMedia,
    int PendingMedia,
    int ProcessingMedia,
    int CompletedMedia,
    int FailedMedia,
    int TotalRegistrations,
    int TotalRatings);

public interface IAdminRepository
{
    Task<AdminUserPage> SearchUsersAsync(
        AdminUserQuery query,
        CancellationToken cancellationToken = default);

    Task<AdminUserRecord?> GetUserByIdAsync(
        int userId,
        CancellationToken cancellationToken = default);

    Task<UpdateUserStateResult> UpdateUserStateAsync(
        int userId,
        UserState newState,
        DateTimeOffset changedAt,
        CancellationToken cancellationToken = default);

    Task<AdminMediaPage> SearchMediaAsync(
        AdminMediaQuery query,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyDictionary<int, IReadOnlyList<AdminMediaRating>>> GetMediaRatingsAsync(
        IReadOnlyCollection<int> mediaIds,
        CancellationToken cancellationToken = default);

    Task<AdminSystemStats> GetSystemStatsAsync(
        CancellationToken cancellationToken = default);
}
