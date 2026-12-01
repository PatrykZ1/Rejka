using MediaFile = backend.Domain.Media.File;

namespace backend.Application.Interfaces.Media;

public sealed record MediaSearchQuery(
    int Page,
    int PageSize,
    string? Sorting,
    bool SortingDescending,
    string? SearchNumber,
    string? FileName,
    string? Comment,
    decimal? Latitude,
    decimal? Longitude,
    double RadiusKm,
    DateTimeOffset? RecordedFrom,
    DateTimeOffset? RecordedTo,
    int? Rating);

public sealed record MediaSearchPage(
    IReadOnlyList<MediaFile> Items,
    int TotalCount);

public sealed record UserMediaSizeRecord(int MediaId, string? BlobName);

public sealed record MediaRatingUpdate(string RegistrationNumber, int Rating);

public sealed record MediaRatingRecord(string RegistrationNumber, int? Rating);

public interface IMediaRepository
{
    Task<int> AddWithActivityRecordAsync(
        MediaFile media,
        string action,
        DateTimeOffset occurredAt,
        long fileSizeBytes,
        bool enqueueMediaAnalysis = false,
        CancellationToken cancellationToken = default);
    Task<IReadOnlyList<UserMediaSizeRecord>> GetMediaWithoutSizeAsync(
        int userId,
        CancellationToken cancellationToken = default);
    Task SetMediaSizeAsync(
        int mediaId,
        long fileSizeBytes,
        CancellationToken cancellationToken = default);
    Task<long> GetStorageUsageByUserAsync(
        int userId,
        CancellationToken cancellationToken = default);
    Task<MediaFile?> GetByIdAsync(int mediaId, CancellationToken cancellationToken = default);
    Task<IReadOnlyList<MediaFile>> GetByUserAsync(
        int userId,
        int page,
        int pageSize,
        CancellationToken cancellationToken = default);
    Task<int> CountByUserAsync(int userId, CancellationToken cancellationToken = default);
    Task<MediaSearchPage> SearchByUserAsync(
        int userId,
        MediaSearchQuery query,
        CancellationToken cancellationToken = default);
    Task<bool> UpdateMetadataAsync(
        int mediaId,
        int userId,
        string? fileName,
        string? comment,
        DateTimeOffset? recordedAt,
        decimal? latitude,
        decimal? longitude,
        IReadOnlyCollection<MediaRatingUpdate>? ratings = null,
        IReadOnlyCollection<string>? removedRegistrations = null,
        CancellationToken cancellationToken = default);
    Task<bool> DeleteAsync(
        int mediaId,
        int userId,
        DateTimeOffset deletedAt,
        CancellationToken cancellationToken = default);
    Task<IReadOnlyDictionary<int, IReadOnlyList<string>>> GetRegistrationsByMediaIdsAsync(
        IReadOnlyCollection<int> mediaIds,
        CancellationToken cancellationToken = default);
    Task<IReadOnlyDictionary<int, IReadOnlyList<MediaRatingRecord>>> GetRatingsByMediaIdsAsync(
        IReadOnlyCollection<int> mediaIds,
        CancellationToken cancellationToken = default);
}
