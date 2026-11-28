using System.Security.Claims;
using backend.API.Controllers;
using backend.API.Models;
using backend.Application.Interfaces.Registrations;
using backend.Application.Interfaces.Storage;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;

namespace backend.UnitTests;

public sealed class RegistrationControllerTests
{
    [Fact]
    public async Task GetContent_UsesAuthenticatedUserAndReturnsRegistrationWithoutRating()
    {
        var repository = new FakeRegistrationRepository
        {
            Page = new RegistrationPage([CreateRecord(rating: null, analysisStatus: "PROCESSING")], 11)
        };
        var controller = CreateController(repository, userId: 42);
        var recordedFrom = DateTimeOffset.Parse("2025-01-01T00:00:00Z");
        var recordedTo = DateTimeOffset.Parse("2025-12-31T23:59:59Z");

        var result = await controller.GetContent(
            page: 2,
            pageSize: 10,
            sorting: "rating",
            sortingDescending: true,
            searchNumber: " bia ",
            latitude: 52.2m,
            longitude: 21m,
            radiusKm: 8,
            recordedFrom: recordedFrom,
            recordedTo: recordedTo);

        var response = Assert.IsType<PaginatedRegistrationResponse>(Assert.IsType<OkObjectResult>(result).Value);
        Assert.Equal(42, repository.UserId);
        Assert.Equal(2, repository.Query!.Page);
        Assert.Equal(10, repository.Query.PageSize);
        Assert.Equal("RATING", repository.Query.Sorting);
        Assert.True(repository.Query.SortingDescending);
        Assert.Equal("BIA", repository.Query.SearchNumber);
        Assert.Equal(52.2m, repository.Query.Latitude);
        Assert.Equal(21m, repository.Query.Longitude);
        Assert.Equal(8, repository.Query.RadiusKm);
        Assert.Equal(recordedFrom, repository.Query.RecordedFrom);
        Assert.Equal(recordedTo, repository.Query.RecordedTo);
        Assert.Equal(11, response.TotalCount);
        Assert.Equal(2, response.TotalPages);
        var registration = Assert.Single(response.Items);
        Assert.Equal("BIA4298", registration.Number);
        Assert.Single(registration.Videos);
        Assert.Equal("PROCESSING", registration.Videos[0].AnalysisStatus);
        Assert.Empty(registration.Ratings);
        Assert.Empty(registration.Videos[0].Ratings);
    }

    [Fact]
    public async Task GetContent_ReturnsBadRequestForIncompleteCoordinates()
    {
        var repository = new FakeRegistrationRepository();
        var controller = CreateController(repository, userId: 42);

        var result = await controller.GetContent(latitude: 52.2m);

        Assert.IsType<BadRequestObjectResult>(result);
        Assert.Equal(0, repository.PageCallCount);
    }

    [Fact]
    public async Task GetContentItem_UsesAuthenticatedUserAndNormalizesRegistrationNumber()
    {
        var repository = new FakeRegistrationRepository
        {
            Records = [CreateRecord(rating: 7)]
        };
        var controller = CreateController(repository, userId: 42);

        var result = await controller.GetContentItem("bia4298", CancellationToken.None);

        var response = Assert.IsType<RegistrationItemResponse>(Assert.IsType<OkObjectResult>(result).Value);
        Assert.Equal(42, repository.UserId);
        Assert.Equal("BIA4298", repository.Number);
        Assert.Equal(7, Assert.Single(response.Ratings).Rating);
        Assert.Equal(7, Assert.Single(Assert.Single(response.Videos).Ratings).Rating);
    }

    [Fact]
    public async Task GetContentItem_ReturnsNotFoundWhenUserHasNoMatchingMedia()
    {
        var repository = new FakeRegistrationRepository();
        var controller = CreateController(repository, userId: 42);

        var result = await controller.GetContentItem("BIA4298", CancellationToken.None);

        Assert.IsType<NotFoundObjectResult>(result);
        Assert.Equal(42, repository.UserId);
    }

    [Fact]
    public async Task Endpoints_ReturnUnauthorizedWithoutAuthenticatedUserId()
    {
        var repository = new FakeRegistrationRepository();
        var controller = CreateController(repository, userId: null);

        var listResult = await controller.GetContent();
        var detailResult = await controller.GetContentItem("BIA4298", CancellationToken.None);

        Assert.IsType<UnauthorizedObjectResult>(listResult);
        Assert.IsType<UnauthorizedObjectResult>(detailResult);
        Assert.Equal(0, repository.PageCallCount);
        Assert.Equal(0, repository.NumberCallCount);
    }

    private static RegistrationController CreateController(FakeRegistrationRepository repository, int? userId)
    {
        var controller = new RegistrationController(repository, new FakeBlobStorageService());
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

    private static RegistrationMediaRecord CreateRecord(int? rating, string analysisStatus = "NOT_REQUESTED")
    {
        return new RegistrationMediaRecord(
            "BIA4298",
            15,
            42,
            null,
            "video.mp4",
            52.2m,
            21m,
            DateTimeOffset.Parse("2025-05-01T12:00:00Z"),
            DateTimeOffset.Parse("2025-05-01T12:01:00Z"),
            null,
            rating,
            analysisStatus);
    }

    private sealed class FakeRegistrationRepository : IRegistrationRepository
    {
        public RegistrationPage Page { get; init; } = new([], 0);
        public IReadOnlyList<RegistrationMediaRecord> Records { get; init; } = [];
        public int? UserId { get; private set; }
        public string? Number { get; private set; }
        public RegistrationQuery? Query { get; private set; }
        public int PageCallCount { get; private set; }
        public int NumberCallCount { get; private set; }

        public Task<RegistrationPage> GetPageAsync(
            int userId,
            RegistrationQuery query,
            CancellationToken cancellationToken = default)
        {
            UserId = userId;
            Query = query;
            PageCallCount++;
            return Task.FromResult(Page);
        }

        public Task<IReadOnlyList<RegistrationMediaRecord>> GetByNumberAsync(
            int userId,
            string number,
            CancellationToken cancellationToken = default)
        {
            UserId = userId;
            Number = number;
            NumberCallCount++;
            return Task.FromResult(Records);
        }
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
