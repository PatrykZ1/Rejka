using System.Security.Claims;
using System.Text.Json;
using backend.API.Controllers;
using backend.API.Models;
using backend.Application.Features.Media;
using backend.Application.Interfaces.Analysis;
using backend.Application.Interfaces.Media;
using backend.Application.Interfaces.Storage;
using backend.Domain.Media;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Logging.Abstractions;
using MediaFile = backend.Domain.Media.File;

namespace backend.UnitTests;

public sealed class MediaControllerTests
{
    [Fact]
    public async Task GetContent_PassesSearchFiltersAndAuthenticatedUserToRepository()
    {
        var repository = new FakeMediaRepository { SearchResult = new MediaSearchPage([], 31) };
        var controller = CreateController(repository, userId: 42);
        var recordedFrom = DateTimeOffset.Parse("2025-01-01T00:00:00Z");
        var recordedTo = DateTimeOffset.Parse("2025-12-31T23:59:59Z");

        var result = await controller.GetContent(
            page: 2,
            pageSize: 10,
            sorting: "rating",
            sortingDescending: true,
            searchTitle: " clip ",
            latitude: 52.2m,
            longitude: 21m,
            radiusKm: 8,
            recordedFrom: recordedFrom,
            recordedTo: recordedTo);

        var response = Assert.IsType<PagedMediaResponse>(Assert.IsType<OkObjectResult>(result).Value);
        Assert.Equal(42, repository.UserId);
        Assert.Equal(2, repository.Query!.Page);
        Assert.Equal(10, repository.Query.PageSize);
        Assert.Equal("RATING", repository.Query.Sorting);
        Assert.True(repository.Query.SortingDescending);
        Assert.Equal("clip", repository.Query.SearchTitle);
        Assert.Equal(52.2m, repository.Query.Latitude);
        Assert.Equal(21m, repository.Query.Longitude);
        Assert.Equal(8, repository.Query.RadiusKm);
        Assert.Equal(recordedFrom, repository.Query.RecordedFrom);
        Assert.Equal(recordedTo, repository.Query.RecordedTo);
        Assert.Equal(31, response.TotalCount);
        Assert.Equal(2, response.CurrentPage);
        Assert.Equal(4, response.TotalPages);

        using var json = JsonDocument.Parse(JsonSerializer.Serialize(
            response,
            new JsonSerializerOptions(JsonSerializerDefaults.Web)));
        Assert.Equal(
            ["items", "totalCount", "currentPage", "totalPages"],
            json.RootElement.EnumerateObject().Select(property => property.Name));
    }

    [Fact]
    public async Task GetContent_UsesTitleSortingByDefault()
    {
        var repository = new FakeMediaRepository();
        var controller = CreateController(repository, userId: 42);

        var result = await controller.GetContent();

        Assert.IsType<OkObjectResult>(result);
        Assert.Equal("TITLE", repository.Query!.Sorting);
        Assert.False(repository.Query.SortingDescending);
        Assert.Equal(5.0, repository.Query.RadiusKm);
    }

    [Fact]
    public async Task GetContent_RejectsSortingValuesOutsideDocumentedOptions()
    {
        var repository = new FakeMediaRepository();
        var controller = CreateController(repository, userId: 42);

        var result = await controller.GetContent(sorting: "NUMBER");

        Assert.IsType<BadRequestObjectResult>(result);
        Assert.Equal(0, repository.SearchCallCount);
    }

    [Fact]
    public async Task GetContent_ReturnsBadRequestForIncompleteCoordinates()
    {
        var repository = new FakeMediaRepository();
        var controller = CreateController(repository, userId: 42);

        var result = await controller.GetContent(latitude: 52.2m);

        Assert.IsType<BadRequestObjectResult>(result);
        Assert.Equal(0, repository.SearchCallCount);
    }

    [Fact]
    public async Task GetContent_ReturnsUnauthorizedWithoutAuthenticatedUserId()
    {
        var repository = new FakeMediaRepository();
        var controller = CreateController(repository, userId: null);

        var result = await controller.GetContent();

        Assert.IsType<UnauthorizedObjectResult>(result);
        Assert.Equal(0, repository.SearchCallCount);
    }

    [Fact]
    public async Task UpdateContentItem_NormalizesAndPassesRemovedRegistrations()
    {
        var repository = new FakeMediaRepository
        {
            Media = new FileImage(
                7,
                "clip.png",
                42,
                null,
                DateTimeOffset.UtcNow,
                null,
                string.Empty,
                FileState.Active,
                null,
                null),
            UpdateResult = true
        };
        var controller = CreateController(repository, userId: 42);

        var result = await controller.UpdateContentItem(
            7,
            new UpdateMediaRequest { RemovedRegistrations = [" bia1234 "] },
            CancellationToken.None);

        Assert.IsType<OkObjectResult>(result);
        Assert.Equal(["BIA1234"], repository.RemovedRegistrations);
    }

    [Fact]
    public async Task UpdateContentItem_NormalizesAndPassesRegistrationsWithoutRatings()
    {
        var repository = new FakeMediaRepository
        {
            Media = new FileImage(
                7,
                "clip.png",
                42,
                null,
                DateTimeOffset.UtcNow,
                null,
                string.Empty,
                FileState.Active,
                null,
                null),
            UpdateResult = true
        };
        var controller = CreateController(repository, userId: 42);

        var result = await controller.UpdateContentItem(
            7,
            new UpdateMediaRequest { Registrations = [" bia1234 "] },
            CancellationToken.None);

        Assert.IsType<OkObjectResult>(result);
        Assert.Equal(["BIA1234"], repository.Registrations);
    }

    [Fact]
    public async Task UpdateContentItem_RejectsDuplicateRemovedRegistrations()
    {
        var repository = new FakeMediaRepository();
        var controller = CreateController(repository, userId: 42);

        var result = await controller.UpdateContentItem(
            7,
            new UpdateMediaRequest { RemovedRegistrations = ["BIA1234", " bia1234 "] },
            CancellationToken.None);

        Assert.IsType<BadRequestObjectResult>(result);
        Assert.Null(repository.RemovedRegistrations);
    }

    [Fact]
    public async Task UpdateContentItem_RejectsRatingAndRemovalForSameRegistration()
    {
        var repository = new FakeMediaRepository();
        var controller = CreateController(repository, userId: 42);

        var result = await controller.UpdateContentItem(
            7,
            new UpdateMediaRequest
            {
                Ratings = [new RegistrationRatingRequest("BIA1234", 7)],
                RemovedRegistrations = [" bia1234 "]
            },
            CancellationToken.None);

        Assert.IsType<BadRequestObjectResult>(result);
        Assert.Null(repository.RemovedRegistrations);
    }

    private static MediaController CreateController(FakeMediaRepository repository, int? userId)
    {
        var storage = new FakeBlobStorageService();
        var uploadMedia = new UploadMedia(
            storage,
            repository,
            new FakeVideoDurationReader(),
            TimeProvider.System,
            NullLogger<UploadMedia>.Instance);
        var controller = new MediaController(uploadMedia, repository, storage, TimeProvider.System);
        controller.ControllerContext = new ControllerContext
        {
            HttpContext = new DefaultHttpContext
            {
                User = userId.HasValue
                    ? new ClaimsPrincipal(new ClaimsIdentity(
                        [new Claim(ClaimTypes.NameIdentifier, userId.Value.ToString())],
                        "test"))
                    : new ClaimsPrincipal(new ClaimsIdentity())
            }
        };
        return controller;
    }

    private sealed class FakeVideoDurationReader : IVideoDurationReader
    {
        public Task<TimeSpan> ReadDurationAsync(
            Stream videoStream,
            CancellationToken cancellationToken = default) =>
            Task.FromResult(TimeSpan.FromMinutes(1));
    }

    private sealed class FakeMediaRepository : IMediaRepository
    {
        public MediaSearchPage SearchResult { get; init; } = new([], 0);
        public MediaFile? Media { get; init; }
        public bool UpdateResult { get; init; }
        public IReadOnlyCollection<string>? Registrations { get; private set; }
        public IReadOnlyCollection<string>? RemovedRegistrations { get; private set; }
        public int? UserId { get; private set; }
        public MediaSearchQuery? Query { get; private set; }
        public int SearchCallCount { get; private set; }

        public Task<int> AddWithActivityRecordAsync(
            MediaFile media,
            string action,
            DateTimeOffset occurredAt,
            long fileSizeBytes,
            bool enqueueMediaAnalysis = false,
            CancellationToken cancellationToken = default) =>
            Task.FromResult(1);

        public Task<IReadOnlyList<UserMediaSizeRecord>> GetMediaWithoutSizeAsync(
            int userId,
            CancellationToken cancellationToken = default) =>
            Task.FromResult<IReadOnlyList<UserMediaSizeRecord>>([]);

        public Task SetMediaSizeAsync(
            int mediaId,
            long fileSizeBytes,
            CancellationToken cancellationToken = default) =>
            Task.CompletedTask;

        public Task<long> GetStorageUsageByUserAsync(
            int userId,
            CancellationToken cancellationToken = default) =>
            Task.FromResult(0L);

        public Task<MediaFile?> GetByIdAsync(int mediaId, CancellationToken cancellationToken = default) =>
            Task.FromResult(Media?.Id == mediaId ? Media : null);

        public Task<IReadOnlyList<MediaFile>> GetByUserAsync(
            int userId,
            int page,
            int pageSize,
            CancellationToken cancellationToken = default) =>
            Task.FromResult<IReadOnlyList<MediaFile>>([]);

        public Task<int> CountByUserAsync(int userId, CancellationToken cancellationToken = default) =>
            Task.FromResult(0);

        public Task<MediaSearchPage> SearchByUserAsync(
            int userId,
            MediaSearchQuery query,
            CancellationToken cancellationToken = default)
        {
            UserId = userId;
            Query = query;
            SearchCallCount++;
            return Task.FromResult(SearchResult);
        }

        public Task<bool> UpdateMetadataAsync(
            int mediaId,
            int userId,
            string? fileName,
            string? comment,
            DateTimeOffset? recordedAt,
            decimal? latitude,
            decimal? longitude,
            IReadOnlyCollection<string>? registrations = null,
            IReadOnlyCollection<MediaRatingUpdate>? ratings = null,
            IReadOnlyCollection<string>? removedRegistrations = null,
            CancellationToken cancellationToken = default)
        {
            Registrations = registrations;
            RemovedRegistrations = removedRegistrations;
            return Task.FromResult(UpdateResult);
        }

        public Task<bool> DeleteAsync(
            int mediaId,
            int userId,
            DateTimeOffset deletedAt,
            CancellationToken cancellationToken = default) =>
            Task.FromResult(false);

        public Task<IReadOnlyDictionary<int, IReadOnlyList<string>>> GetRegistrationsByMediaIdsAsync(
            IReadOnlyCollection<int> mediaIds,
            CancellationToken cancellationToken = default) =>
            Task.FromResult<IReadOnlyDictionary<int, IReadOnlyList<string>>>(new Dictionary<int, IReadOnlyList<string>>());

        public Task<IReadOnlyDictionary<int, IReadOnlyList<MediaRatingRecord>>> GetRatingsByMediaIdsAsync(
            IReadOnlyCollection<int> mediaIds,
            CancellationToken cancellationToken = default) =>
            Task.FromResult<IReadOnlyDictionary<int, IReadOnlyList<MediaRatingRecord>>>(
                new Dictionary<int, IReadOnlyList<MediaRatingRecord>>());
    }

    private sealed class FakeBlobStorageService : IBlobStorageService
    {
        public Task<string> UploadBlobAsync(
            string blobName,
            Stream content,
            string contentType,
            CancellationToken cancellationToken = default) =>
            Task.FromResult(blobName);

        public Task<Stream> DownloadBlobAsync(string blobName, CancellationToken cancellationToken = default) =>
            Task.FromResult<Stream>(new MemoryStream());

        public Task<long?> GetBlobSizeAsync(string blobName, CancellationToken cancellationToken = default) =>
            Task.FromResult<long?>(null);

        public string GenerateSasUri(string blobName, TimeSpan validFor) => blobName;

        public Task DeleteBlobAsync(string blobName, CancellationToken cancellationToken = default) =>
            Task.CompletedTask;
    }
}
