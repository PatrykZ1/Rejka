using System.Globalization;
using System.Security.Claims;
using System.Text;
using backend.API.Models;
using backend.Application.Interfaces.Admin;
using backend.Application.Interfaces.Media;
using backend.Application.Interfaces.Storage;
using backend.Domain.Media;
using backend.Domain.Users;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace backend.API.Controllers;

[ApiController]
[Route("admin")]
[Authorize(Roles = "ADMIN")]
public sealed class AdminController : ControllerBase
{
    private readonly IAdminRepository _adminRepository;
    private readonly IMediaRepository _mediaRepository;
    private readonly IBlobStorageService _blobStorageService;
    private readonly TimeProvider _timeProvider;

    public AdminController(
        IAdminRepository adminRepository,
        IMediaRepository mediaRepository,
        IBlobStorageService blobStorageService,
        TimeProvider timeProvider)
    {
        _adminRepository = adminRepository;
        _mediaRepository = mediaRepository;
        _blobStorageService = blobStorageService;
        _timeProvider = timeProvider;
    }

    [HttpGet("users")]
    [ProducesResponseType(typeof(PaginatedUserResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> GetUsers(
        [FromQuery] int page = 1,
        [FromQuery] int pageSize = 20,
        [FromQuery] string sorting = "USERNAME",
        [FromQuery] bool sortingDescending = false,
        [FromQuery] string? searchUsername = null,
        [FromQuery] string? email = null,
        [FromQuery] string? state = null,
        [FromQuery] DateTimeOffset? createdFrom = null,
        [FromQuery] DateTimeOffset? createdTo = null,
        CancellationToken cancellationToken = default)
    {
        sorting = sorting.Trim().ToUpperInvariant();
        if (page < 1
            || pageSize is < 1 or > 100
            || sorting is not ("USERNAME" or "EMAIL" or "CREATED_AT" or "DELETED_AT")
            || searchUsername?.Length > 64
            || email?.Length > 255
            || createdFrom > createdTo)
        {
            return BadRequest(new { message = "Nieprawidłowe parametry filtrowania lub sortowania." });
        }

        UserState? parsedState = null;
        if (!string.IsNullOrWhiteSpace(state))
        {
            if (!Enum.TryParse<UserState>(state, true, out var value) || !Enum.IsDefined(value))
            {
                return BadRequest(new { message = "Nieprawidłowy stan użytkownika." });
            }

            parsedState = value;
        }

        var query = new AdminUserQuery(
            page,
            pageSize,
            sorting,
            sortingDescending,
            Normalize(searchUsername),
            Normalize(email),
            parsedState,
            createdFrom,
            createdTo);
        var result = await _adminRepository.SearchUsersAsync(query, cancellationToken);
        var totalPages = (int)Math.Ceiling(result.TotalCount / (double)pageSize);
        if (page > Math.Max(totalPages, 1))
        {
            return NotFound(new { message = "Nie znaleziono strony z użytkownikami." });
        }

        return Ok(new PaginatedUserResponse(
            result.Items.Select(MapUser).ToArray(),
            result.TotalCount,
            page,
            totalPages));
    }

    [HttpGet("users/{userId:int}")]
    [ProducesResponseType(typeof(AdminUserResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> GetUser(int userId, CancellationToken cancellationToken)
    {
        var user = await _adminRepository.GetUserByIdAsync(userId, cancellationToken);
        return user is null
            ? NotFound(new { message = "Nie znaleziono użytkownika." })
            : Ok(MapUser(user));
    }

    [HttpPatch("users/{userId:int}/state")]
    [ProducesResponseType(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> UpdateUserState(
        int userId,
        [FromBody] UserStateUpdateRequest request,
        CancellationToken cancellationToken)
    {
        if (!Enum.TryParse<UserState>(request.NewState, true, out var newState)
            || !Enum.IsDefined(newState))
        {
            return BadRequest(new { message = "Nieprawidłowy stan użytkownika." });
        }

        var result = await _adminRepository.UpdateUserStateAsync(
            userId,
            newState,
            _timeProvider.GetUtcNow(),
            cancellationToken);
        return result switch
        {
            UpdateUserStateResult.Updated => Ok(new { message = "Stan użytkownika został zmieniony." }),
            UpdateUserStateResult.UserNotFound => NotFound(new { message = "Nie znaleziono użytkownika." }),
            UpdateUserStateResult.InvalidTransition => BadRequest(new { message = "Niedozwolona zmiana stanu użytkownika." }),
            _ => throw new InvalidOperationException($"Unknown state update result '{result}'.")
        };
    }

    [HttpGet("media")]
    [ProducesResponseType(typeof(PaginatedAdminMediaResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> GetMedia(
        [FromQuery] int page = 1,
        [FromQuery] int pageSize = 20,
        [FromQuery] string sorting = "TITLE",
        [FromQuery] bool sortingDescending = false,
        [FromQuery] string? searchTitle = null,
        [FromQuery] string? searchUsername = null,
        [FromQuery] decimal? latitude = null,
        [FromQuery] decimal? longitude = null,
        [FromQuery] double radiusKm = 5,
        [FromQuery] DateTimeOffset? recordedFrom = null,
        [FromQuery] DateTimeOffset? recordedTo = null,
        CancellationToken cancellationToken = default)
    {
        sorting = sorting.Trim().ToUpperInvariant();
        if (page < 1
            || pageSize is < 1 or > 100
            || sorting is not ("TITLE" or "RECORDED_AT" or "RATING")
            || searchTitle?.Length > 255
            || searchUsername?.Length > 64
            || latitude.HasValue != longitude.HasValue
            || latitude is < -90m or > 90m
            || longitude is < -180m or > 180m
            || !double.IsFinite(radiusKm)
            || radiusKm <= 0
            || recordedFrom > recordedTo)
        {
            return BadRequest(new { message = "Nieprawidłowe parametry filtrowania lub sortowania." });
        }

        var result = await _adminRepository.SearchMediaAsync(
            new AdminMediaQuery(
                page,
                pageSize,
                sorting,
                sortingDescending,
                Normalize(searchTitle),
                Normalize(searchUsername),
                latitude,
                longitude,
                radiusKm,
                recordedFrom,
                recordedTo),
            cancellationToken);
        var totalPages = (int)Math.Ceiling(result.TotalCount / (double)pageSize);
        if (page > Math.Max(totalPages, 1))
        {
            return NotFound(new { message = "Nie znaleziono strony z mediami." });
        }

        var ratings = await _adminRepository.GetMediaRatingsAsync(
            result.Items.Select(media => media.Id).ToArray(),
            cancellationToken);
        var items = result.Items.Select(media =>
        {
            var mediaRatings = ratings.GetValueOrDefault(media.Id, Array.Empty<AdminMediaRating>());
            return MapMedia(media, mediaRatings);
        }).ToArray();

        return Ok(new PaginatedAdminMediaResponse(items, result.TotalCount, page, totalPages));
    }

    [HttpGet("media/{mediaId:int}")]
    [ProducesResponseType(typeof(MediaItemResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> GetMediaById(int mediaId, CancellationToken cancellationToken)
    {
        var media = await _mediaRepository.GetByIdAsync(mediaId, cancellationToken);
        if (media is null || media.State == FileState.Deleted)
        {
            return NotFound(new { message = "Nie znaleziono medium." });
        }

        var ratings = await _adminRepository.GetMediaRatingsAsync([media.Id], cancellationToken);
        return Ok(MapMedia(media, ratings.GetValueOrDefault(media.Id, Array.Empty<AdminMediaRating>())));
    }

    [HttpDelete("media/{mediaId:int}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> DeleteMedia(int mediaId, CancellationToken cancellationToken)
    {
        var media = await _mediaRepository.GetByIdAsync(mediaId, cancellationToken);
        if (media is null || media.State == FileState.Deleted)
        {
            return NotFound(new { message = "Nie znaleziono medium." });
        }

        var deleted = await _mediaRepository.DeleteAsync(
            media.Id,
            media.UserId,
            _timeProvider.GetUtcNow(),
            cancellationToken);
        if (!deleted)
        {
            return NotFound(new { message = "Nie znaleziono medium." });
        }

        if (media.MediaUrl is not null)
        {
            await _blobStorageService.DeleteBlobAsync(media.MediaUrl, cancellationToken);
        }

        return NoContent();
    }

    [HttpGet("stats")]
    [ProducesResponseType(typeof(AdminSystemStatsResponse), StatusCodes.Status200OK)]
    public async Task<IActionResult> GetStats(CancellationToken cancellationToken)
    {
        var stats = await _adminRepository.GetSystemStatsAsync(cancellationToken);
        var generatedAt = _timeProvider.GetUtcNow().ToString("O", CultureInfo.InvariantCulture);
        var csv = string.Join("\r\n",
        [
            "metric,value",
            $"generatedAtUtc,{generatedAt}",
            $"users.total,{stats.TotalUsers}",
            $"users.active,{stats.ActiveUsers}",
            $"users.admin,{stats.AdminUsers}",
            $"users.blocked,{stats.BlockedUsers}",
            $"users.deleted,{stats.DeletedUsers}",
            $"media.total,{stats.TotalMedia}",
            $"media.deleted,{stats.DeletedMedia}",
            $"media.notRequested,{stats.NotRequestedMedia}",
            $"media.pending,{stats.PendingMedia}",
            $"media.processing,{stats.ProcessingMedia}",
            $"media.completed,{stats.CompletedMedia}",
            $"media.failed,{stats.FailedMedia}",
            $"registrations.total,{stats.TotalRegistrations}",
            $"ratings.total,{stats.TotalRatings}"
        ]) + "\r\n";
        var blobName = $"admin/stats/{Guid.NewGuid():N}.csv";
        await using var stream = new MemoryStream(Encoding.UTF8.GetBytes(csv));
        await _blobStorageService.UploadBlobAsync(blobName, stream, "text/csv; charset=utf-8", cancellationToken);
        var statsFileUrl = _blobStorageService.GenerateSasUri(blobName, TimeSpan.FromHours(24));
        return Ok(new AdminSystemStatsResponse(statsFileUrl));
    }

    private static AdminUserResponse MapUser(AdminUserRecord user) =>
        new(
            user.Id,
            user.Username,
            user.Email,
            user.State.ToString().ToUpperInvariant(),
            user.CreatedAt,
            user.DeletedAt);

    private MediaItemResponse MapMedia(
        Domain.Media.File media,
        IReadOnlyList<AdminMediaRating> mediaRatings)
    {
        var registrations = mediaRatings
            .Select(rating => rating.RegistrationNumber)
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .ToArray();
        var ratings = mediaRatings
            .Where(rating => rating.Rating.HasValue)
            .Select(rating => new RegistrationRatingResponse(rating.RegistrationNumber, rating.Rating!.Value))
            .ToArray();

        return new MediaItemResponse(
            media.Id,
            media.UserId,
            media.MediaUrl is null ? null : _blobStorageService.GenerateSasUri(media.MediaUrl, TimeSpan.FromHours(24)),
            media.FileName,
            media.Location?.Latitude,
            media.Location?.Longitude,
            media.RecordedAt?.ToUniversalTime().ToString("O", CultureInfo.InvariantCulture),
            media.UploadedAt.ToUniversalTime().ToString("O", CultureInfo.InvariantCulture),
            media.Comment ?? string.Empty,
            registrations,
            ratings,
            media.AnalysisStatus.ToString().ToUpperInvariant());
    }

    private static string? Normalize(string? value) =>
        string.IsNullOrWhiteSpace(value) ? null : value.Trim();
}
