using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Http;

namespace backend.API.Models;

public sealed record RegistrationRatingResponse(
    string Registration,
    int Rating);

public sealed record MediaItemResponse(
    int Id,
    int UserId,
    string? Url,
    string FileName,
    decimal? Latitude,
    decimal? Longitude,
    string? RecordedAt,
    string? UploadedAt,
    string Comment,
    IReadOnlyList<string> Registrations,
    IReadOnlyList<RegistrationRatingResponse> Ratings,
    string AnalysisStatus);

public sealed class UploadMediaRequest
{
    [Required]
    public required IFormFile File { get; set; }

    public decimal? Latitude { get; set; }

    public decimal? Longitude { get; set; }

    public DateTimeOffset? RecordedAt { get; set; }

    public string? Comment { get; set; }
}

public sealed class UpdateMediaRequest
{
    public string? FileName { get; set; }
    public decimal? Latitude { get; set; }
    public decimal? Longitude { get; set; }
    public DateTimeOffset? RecordedAt { get; set; }
    public string? Comment { get; set; }
    public IReadOnlyList<string>? Registrations { get; set; }
    public IReadOnlyList<RegistrationRatingRequest>? Ratings { get; set; }
    public IReadOnlyList<string>? RemovedRegistrations { get; set; }
}

public sealed record RegistrationRatingRequest(
    string Registration,
    int Rating);

public sealed record PagedMediaResponse(
    IReadOnlyList<MediaItemResponse> Items,
    int TotalCount,
    int CurrentPage,
    int TotalPages);
