using System.Text;
using backend.API.Controllers;
using backend.API.Models;
using backend.Application.Interfaces.Admin;
using backend.Application.Interfaces.Media;
using backend.Application.Interfaces.Storage;
using backend.Domain.Media;
using backend.Domain.Users;
using Microsoft.AspNetCore.Mvc;
using MediaFile = backend.Domain.Media.File;

namespace backend.UnitTests;

public sealed class AdminControllerTests
{
    [Fact]
    public async Task GetUsers_NormalizesFiltersAndReturnsPaginationMetadata()
    {
        var adminRepository = new FakeAdminRepository
        {
            UsersPage = new AdminUserPage(
                [new AdminUserRecord(5, "admin", "admin@example.com", UserState.Admin, DateTimeOffset.UtcNow, null)],
                21)
        };
        var controller = CreateController(adminRepository, new FakeMediaRepository(), new FakeBlobStorage());

        var result = await controller.GetUsers(
            page: 2,
            pageSize: 10,
            sorting: "email",
            searchUsername: " admin ",
            email: " example.com ",
            state: "active");

        var response = Assert.IsType<PaginatedUserResponse>(Assert.IsType<OkObjectResult>(result).Value);
        Assert.Equal(2, response.CurrentPage);
        Assert.Equal(3, response.TotalPages);
        Assert.Equal("EMAIL", adminRepository.UserQuery!.Sorting);
        Assert.Equal("admin", adminRepository.UserQuery.SearchUsername);
        Assert.Equal("example.com", adminRepository.UserQuery.Email);
        Assert.Equal(UserState.Active, adminRepository.UserQuery.State);
        Assert.Equal("ADMIN", Assert.Single(response.Items).State);
    }

    [Fact]
    public async Task GetMedia_NormalizesFiltersAndMapsRatings()
    {
        var media = CreateMedia();
        var adminRepository = new FakeAdminRepository
        {
            MediaPage = new AdminMediaPage([media], 1),
            Ratings = new Dictionary<int, IReadOnlyList<AdminMediaRating>>
            {
                [media.Id] = [new AdminMediaRating("BIA4298", 7)]
            }
        };
        var controller = CreateController(adminRepository, new FakeMediaRepository { Media = media }, new FakeBlobStorage());

        var result = await controller.GetMedia(
            searchTitle: " clip ",
            searchUsername: " user ",
            latitude: 52.2m,
            longitude: 21m,
            recordedFrom: DateTimeOffset.Parse("2025-01-01T00:00:00Z"),
            recordedTo: DateTimeOffset.Parse("2025-12-31T00:00:00Z"));

        var response = Assert.IsType<PaginatedAdminMediaResponse>(Assert.IsType<OkObjectResult>(result).Value);
        Assert.Equal("clip", adminRepository.MediaQuery!.SearchTitle);
        Assert.Equal("user", adminRepository.MediaQuery.SearchUsername);
        Assert.Equal(52.2m, adminRepository.MediaQuery.Latitude);
        Assert.Equal("BIA4298", Assert.Single(response.Items[0].Registrations));
        Assert.Equal(7, Assert.Single(response.Items[0].Ratings).Rating);
    }

    [Fact]
    public async Task UpdateUserState_RejectsUnknownStateWithoutCallingRepository()
    {
        var adminRepository = new FakeAdminRepository();
        var controller = CreateController(adminRepository, new FakeMediaRepository(), new FakeBlobStorage());

        var result = await controller.UpdateUserState(
            1,
            new UserStateUpdateRequest { NewState = "OWNER" },
            CancellationToken.None);

        Assert.IsType<BadRequestObjectResult>(result);
        Assert.Equal(0, adminRepository.UpdateStateCallCount);
    }

    [Fact]
    public async Task UpdateUserState_UpdatesStateWhenRequestIsValid()
    {
        var adminRepository = new FakeAdminRepository();
        var controller = CreateController(adminRepository, new FakeMediaRepository(), new FakeBlobStorage());

        var result = await controller.UpdateUserState(
            1,
            new UserStateUpdateRequest { NewState = "BLOCKED" },
            CancellationToken.None);

        Assert.IsType<OkObjectResult>(result);
        Assert.Equal(1, adminRepository.UpdateStateCallCount);
        Assert.Equal(UserState.Blocked, adminRepository.UpdatedUserState);
    }

    [Fact]
    public async Task DeleteMedia_UsesMediaOwnerAndDeletesBlob()
    {
        var media = CreateMedia();
        var mediaRepository = new FakeMediaRepository { Media = media, DeleteResult = true };
        var storage = new FakeBlobStorage();
        var controller = CreateController(new FakeAdminRepository(), mediaRepository, storage);

        var result = await controller.DeleteMedia(media.Id, CancellationToken.None);

        Assert.IsType<NoContentResult>(result);
        Assert.Equal(media.UserId, mediaRepository.DeletedUserId);
        Assert.Equal(media.MediaUrl, storage.DeletedBlobName);
    }

    [Fact]
    public async Task GetStats_UploadsCsvAndReturnsTemporaryUrl()
    {
        var adminRepository = new FakeAdminRepository
        {
            Stats = new AdminSystemStats(9, 4, 1, 2, 2, 3, 1, 1, 0, 0, 1, 1, 6, 5)
        };
        var storage = new FakeBlobStorage();
        var controller = CreateController(adminRepository, new FakeMediaRepository(), storage);

        var result = await controller.GetStats(CancellationToken.None);

        var response = Assert.IsType<AdminSystemStatsResponse>(Assert.IsType<OkObjectResult>(result).Value);
        Assert.Equal(storage.SasUrl, response.StatsFileUrl);
        Assert.Contains("users.total,9", storage.UploadedContent);
        Assert.Contains("media.completed,1", storage.UploadedContent);
        Assert.Contains("registrations.total,6", storage.UploadedContent);
        Assert.Equal("text/csv; charset=utf-8", storage.UploadedContentType);
    }

    private static AdminController CreateController(
        FakeAdminRepository adminRepository,
        FakeMediaRepository mediaRepository,
        FakeBlobStorage storage) =>
        new(adminRepository, mediaRepository, storage, TimeProvider.System);

    private static FileImage CreateMedia() =>
        new(
            id: 33,
            fileName: "clip.mp4",
            userId: 42,
            mediaUrl: "media/clip.mp4",
            uploadedAt: DateTimeOffset.Parse("2025-05-01T12:01:00Z"),
            recordedAt: DateTimeOffset.Parse("2025-05-01T12:00:00Z"),
            comment: null,
            state: FileState.Active,
            locationId: null,
            location: null);

    private sealed class FakeAdminRepository : IAdminRepository
    {
        public AdminUserPage UsersPage { get; init; } = new([], 0);
        public AdminMediaPage MediaPage { get; init; } = new([], 0);
        public IReadOnlyDictionary<int, IReadOnlyList<AdminMediaRating>> Ratings { get; init; } =
            new Dictionary<int, IReadOnlyList<AdminMediaRating>>();
        public AdminSystemStats Stats { get; init; } = new(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0);
        public AdminMediaQuery? MediaQuery { get; private set; }
        public AdminUserQuery? UserQuery { get; private set; }
        public UserState? UpdatedUserState { get; private set; }
        public int UpdateStateCallCount { get; private set; }

        public Task<AdminUserPage> SearchUsersAsync(
            AdminUserQuery query,
            CancellationToken cancellationToken = default)
        {
            UserQuery = query;
            return Task.FromResult(UsersPage);
        }

        public Task<AdminUserRecord?> GetUserByIdAsync(
            int userId,
            CancellationToken cancellationToken = default) =>
            Task.FromResult<AdminUserRecord?>(null);

        public Task<UpdateUserStateResult> UpdateUserStateAsync(
            int userId,
            UserState newState,
            DateTimeOffset changedAt,
            CancellationToken cancellationToken = default)
        {
            UpdateStateCallCount++;
            UpdatedUserState = newState;
            return Task.FromResult(UpdateUserStateResult.Updated);
        }

        public Task<AdminMediaPage> SearchMediaAsync(
            AdminMediaQuery query,
            CancellationToken cancellationToken = default)
        {
            MediaQuery = query;
            return Task.FromResult(MediaPage);
        }

        public Task<IReadOnlyDictionary<int, IReadOnlyList<AdminMediaRating>>> GetMediaRatingsAsync(
            IReadOnlyCollection<int> mediaIds,
            CancellationToken cancellationToken = default) =>
            Task.FromResult(Ratings);

        public Task<AdminSystemStats> GetSystemStatsAsync(CancellationToken cancellationToken = default) =>
            Task.FromResult(Stats);
    }

    private sealed class FakeMediaRepository : IMediaRepository
    {
        public MediaFile? Media { get; init; }
        public bool DeleteResult { get; init; }
        public int? DeletedUserId { get; private set; }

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
            Task.FromResult(Media);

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
            CancellationToken cancellationToken = default) =>
            Task.FromResult(new MediaSearchPage([], 0));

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
            CancellationToken cancellationToken = default) =>
            Task.FromResult(false);

        public Task<bool> DeleteAsync(
            int mediaId,
            int userId,
            DateTimeOffset deletedAt,
            CancellationToken cancellationToken = default)
        {
            DeletedUserId = userId;
            return Task.FromResult(DeleteResult);
        }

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

    private sealed class FakeBlobStorage : IBlobStorageService
    {
        public string SasUrl { get; } = "https://storage.example/stats.csv";
        public string? UploadedContent { get; private set; }
        public string? UploadedContentType { get; private set; }
        public string? DeletedBlobName { get; private set; }

        public Task<string> UploadBlobAsync(
            string blobName,
            Stream content,
            string contentType,
            CancellationToken cancellationToken = default)
        {
            using var reader = new StreamReader(content, Encoding.UTF8, leaveOpen: true);
            UploadedContent = reader.ReadToEnd();
            UploadedContentType = contentType;
            return Task.FromResult(blobName);
        }

        public Task<Stream> DownloadBlobAsync(string blobName, CancellationToken cancellationToken = default) =>
            Task.FromResult<Stream>(new MemoryStream());

        public Task<long?> GetBlobSizeAsync(string blobName, CancellationToken cancellationToken = default) =>
            Task.FromResult<long?>(null);

        public string GenerateSasUri(string blobName, TimeSpan validFor) => SasUrl;

        public Task DeleteBlobAsync(string blobName, CancellationToken cancellationToken = default)
        {
            DeletedBlobName = blobName;
            return Task.CompletedTask;
        }
    }
}
