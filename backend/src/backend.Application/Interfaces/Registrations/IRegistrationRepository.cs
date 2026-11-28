namespace backend.Application.Interfaces.Registrations;

public sealed record RegistrationQuery(
    int Page,
    int PageSize,
    string Sorting,
    bool SortingDescending,
    string? SearchNumber,
    decimal? Latitude,
    decimal? Longitude,
    double RadiusKm,
    DateTimeOffset? RecordedFrom,
    DateTimeOffset? RecordedTo,
    int? Rating);

public sealed record RegistrationMediaRecord(
    string RegistrationNumber,
    int MediaId,
    int UserId,
    string? MediaUrl,
    string FileName,
    decimal? Latitude,
    decimal? Longitude,
    DateTimeOffset? RecordedAt,
    DateTimeOffset UploadedAt,
    string? Comment,
    int? Rating,
    string AnalysisStatus);

public sealed record RegistrationPage(
    IReadOnlyList<RegistrationMediaRecord> Items,
    int TotalCount);

public interface IRegistrationRepository
{
    Task<RegistrationPage> GetPageAsync(
        int userId,
        RegistrationQuery query,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyList<RegistrationMediaRecord>> GetByNumberAsync(
        int userId,
        string number,
        CancellationToken cancellationToken = default);
}
