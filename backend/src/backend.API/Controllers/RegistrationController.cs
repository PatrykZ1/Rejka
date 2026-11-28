using System.Globalization;
using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using backend.API.Models;
using backend.Application.Interfaces.Registrations;
using backend.Application.Interfaces.Storage;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace backend.API.Controllers;

[ApiController]
[Route("registration")]
public sealed class RegistrationController : ControllerBase
{
    private readonly IRegistrationRepository _registrationRepository;
    private readonly IBlobStorageService _blobStorageService;

    public RegistrationController(
        IRegistrationRepository registrationRepository,
        IBlobStorageService blobStorageService)
    {
        _registrationRepository = registrationRepository;
        _blobStorageService = blobStorageService;
    }

    [Authorize]
    [HttpGet("content")]
    [ProducesResponseType(typeof(PaginatedRegistrationResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> GetContent(
        [FromQuery] int page = 1,
        [FromQuery] int pageSize = 20,
        [FromQuery] string sorting = "NUMBER",
        [FromQuery] bool sortingDescending = false,
        [FromQuery] string? searchNumber = null,
        [FromQuery] decimal? latitude = null,
        [FromQuery] decimal? longitude = null,
        [FromQuery] double radiusKm = 5.0,
        [FromQuery] DateTimeOffset? recordedFrom = null,
        [FromQuery] DateTimeOffset? recordedTo = null,
        [FromQuery] int? rating = null,
        CancellationToken cancellationToken = default)
    {
        var userId = GetCurrentUserId();
        if (userId == null)
        {
            return Unauthorized(new { message = "Brak autoryzacji (nieprawidłowy token)." });
        }

        if (page < 1 || pageSize is < 1 or > 100)
        {
            return BadRequest(new { message = "Parametry page muszą być dodatnie; pageSize musi mieścić się w zakresie 1-100." });
        }

        sorting = sorting.ToUpperInvariant();
        if (sorting is not ("NUMBER" or "RECORDED_AT" or "RATING")
            || searchNumber?.Length > 16
            || latitude.HasValue != longitude.HasValue
            || latitude is < -90m or > 90m
            || longitude is < -180m or > 180m
            || !double.IsFinite(radiusKm)
            || radiusKm <= 0
            || recordedFrom > recordedTo)
        {
            return BadRequest(new { message = "Nieprawidłowe parametry filtrowania lub sortowania." });
        }

        var query = new RegistrationQuery(
            page,
            pageSize,
            sorting,
            sortingDescending,
            string.IsNullOrWhiteSpace(searchNumber) ? null : searchNumber.Trim().ToUpperInvariant(),
            latitude,
            longitude,
            radiusKm,
            recordedFrom,
            recordedTo,
            rating);
        var result = await _registrationRepository.GetPageAsync(userId.Value, query, cancellationToken);
        var items = MapItems(result.Items);
        var totalPages = (int)Math.Ceiling(result.TotalCount / (double)pageSize);
        return Ok(new PaginatedRegistrationResponse(items, result.TotalCount, page, totalPages));
    }

    [Authorize]
    [HttpGet("content/{registrationId}")]
    [ProducesResponseType(typeof(RegistrationItemResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> GetContentItem(string registrationId, CancellationToken cancellationToken)
    {
        var userId = GetCurrentUserId();
        if (userId == null)
        {
            return Unauthorized(new { message = "Brak autoryzacji (nieprawidłowy token)." });
        }

        if (registrationId.Length > 16)
        {
            return NotFound(new { message = "Nie znaleziono rejestracji." });
        }

        var records = await _registrationRepository.GetByNumberAsync(
            userId.Value,
            registrationId.Trim().ToUpperInvariant(),
            cancellationToken);
        if (records.Count == 0)
        {
            return NotFound(new { message = "Nie znaleziono rejestracji." });
        }

        return Ok(MapItems(records)[0]);
    }

    private int? GetCurrentUserId()
    {
        var subClaim = User.FindFirst(ClaimTypes.NameIdentifier)?.Value
            ?? User.FindFirst(JwtRegisteredClaimNames.Sub)?.Value
            ?? User.FindFirst("sub")?.Value;

        return int.TryParse(subClaim, NumberStyles.Integer, CultureInfo.InvariantCulture, out var userId)
            ? userId
            : null;
    }

    private IReadOnlyList<RegistrationItemResponse> MapItems(IReadOnlyList<RegistrationMediaRecord> records)
    {
        return records
            .GroupBy(record => record.RegistrationNumber)
            .Select(group =>
            {
                var videos = group.Select(record =>
                {
                    var sasUrl = record.MediaUrl is null
                        ? null
                        : _blobStorageService.GenerateSasUri(record.MediaUrl, TimeSpan.FromHours(24));
                    var rating = record.Rating.HasValue
                        ? new[] { new RegistrationRatingResponse(record.RegistrationNumber, record.Rating.Value) }
                        : Array.Empty<RegistrationRatingResponse>();

                    return new MediaItemResponse(
                        record.MediaId,
                        record.UserId,
                        sasUrl,
                        record.FileName,
                        record.Latitude,
                        record.Longitude,
                        record.RecordedAt?.ToUniversalTime().ToString("O", CultureInfo.InvariantCulture),
                        record.UploadedAt.ToUniversalTime().ToString("O", CultureInfo.InvariantCulture),
                        record.Comment ?? string.Empty,
                        new[] { record.RegistrationNumber },
                        rating,
                        record.AnalysisStatus.ToUpperInvariant());
                }).ToArray();

                var locationRecords = group
                    .Where(record => record.Latitude.HasValue && record.Longitude.HasValue && record.RecordedAt.HasValue)
                    .ToArray();
                var locations = locationRecords
                    .Select(record => new LocationPointResponse(record.Latitude!.Value, record.Longitude!.Value))
                    .ToArray();
                var recordedAt = locationRecords
                    .Select(record => record.RecordedAt!.Value)
                    .ToArray();
                var ratings = group
                    .Where(record => record.Rating.HasValue)
                    .Select(record => new RegistrationRatingResponse(group.Key, record.Rating!.Value))
                    .ToArray();

                return new RegistrationItemResponse(group.Key, videos, locations, recordedAt, ratings);
            })
            .ToArray();
    }
}
