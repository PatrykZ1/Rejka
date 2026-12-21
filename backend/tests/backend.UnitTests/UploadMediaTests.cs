using System.IO;
using System.Text;
using backend.Application.Features.Media;
using backend.Application.Interfaces.Analysis;
using backend.Application.Interfaces.Media;
using backend.Application.Interfaces.Storage;
using backend.Domain.Locations;
using backend.Domain.Media;
using MediaFile = backend.Domain.Media.File;
using Microsoft.Extensions.Logging.Abstractions;

namespace backend.UnitTests;

public sealed class UploadMediaTests
{
    private static readonly DateTimeOffset Now = DateTimeOffset.Parse("2026-11-18T12:00:00Z");

    [Fact]
    public async Task UploadMedia_SuccessfullyUploadsImageAndSavesToDatabase()
    {
        // Arrange
        var fakeStorage = new FakeBlobStorageService();
        var fakeRepo = new FakeMediaRepository();
        var timeProvider = new TestTimeProvider(Now);

        var useCase = CreateUseCase(fakeStorage, fakeRepo, timeProvider);

        using var memoryStream = new MemoryStream([0xFF, 0xD8, 0xFF, 0x00]);
        var command = new UploadMediaCommand(
            UserId: 42,
            FileName: "car_photo.jpg",
            ContentType: "image/jpeg",
            FileStream: memoryStream,
            Latitude: 52.2297m,
            Longitude: 21.0122m,
            RecordedAt: Now.AddMinutes(-5),
            Comment: "Zdjęcie z trasy");

        // Act
        var result = await useCase.ExecuteAsync(command);

        // Assert
        Assert.Equal(UploadMediaStatus.Success, result.Status);
        Assert.NotNull(result.Media);
        Assert.Equal("car_photo.jpg", result.Media.FileName);
        Assert.Equal(42, result.Media.UserId);
        Assert.Equal(FileState.Active, result.Media.State);
        Assert.Equal(Now, result.Media.UploadedAt);
        Assert.Equal("Zdjęcie z trasy", result.Media.Comment);
        Assert.NotNull(result.Media.Location);
        Assert.Equal(52.2297m, result.Media.Location.Latitude);
        Assert.Equal(21.0122m, result.Media.Location.Longitude);

        Assert.Single(fakeStorage.UploadedBlobs);
        Assert.NotNull(result.SasUrl);
        Assert.Single(fakeRepo.AddedMedia);
        Assert.Equal(1, fakeRepo.AddedMedia[0].Id);
        Assert.Equal(memoryStream.Length, Assert.Single(fakeRepo.AddedFileSizes));
        Assert.Contains(fakeRepo.ActivityRecords, r => r.Action == "UPLOAD" && r.MediaId == 1);
        Assert.True(fakeRepo.AnalysisRequested.Single());
        Assert.Equal(MediaAnalysisStatus.Pending, result.Media.AnalysisStatus);
    }

    [Fact]
    public async Task UploadMedia_RejectsUnsupportedExtensionOrMimeType()
    {
        // Arrange
        var fakeStorage = new FakeBlobStorageService();
        var fakeRepo = new FakeMediaRepository();
        var timeProvider = new TestTimeProvider(Now);

        var useCase = CreateUseCase(fakeStorage, fakeRepo, timeProvider);

        using var memoryStream = new MemoryStream([1, 2, 3]);
        var command = new UploadMediaCommand(
            UserId: 42,
            FileName: "notes.pdf",
            ContentType: "application/pdf",
            FileStream: memoryStream);

        // Act
        var result = await useCase.ExecuteAsync(command);

        // Assert
        Assert.Equal(UploadMediaStatus.UnsupportedMediaType, result.Status);
        Assert.Null(result.Media);
        Assert.Empty(fakeStorage.UploadedBlobs);
        Assert.Empty(fakeRepo.AddedMedia);
    }

    [Fact]
    public async Task UploadMedia_RejectsInvalidUserIdOrEmptyFile()
    {
        // Arrange
        var fakeStorage = new FakeBlobStorageService();
        var fakeRepo = new FakeMediaRepository();
        var timeProvider = new TestTimeProvider(Now);

        var useCase = CreateUseCase(fakeStorage, fakeRepo, timeProvider);

        using var emptyStream = new MemoryStream([]);
        var command = new UploadMediaCommand(
            UserId: 0,
            FileName: "test.png",
            ContentType: "image/png",
            FileStream: emptyStream);

        // Act
        var result = await useCase.ExecuteAsync(command);

        // Assert
        Assert.Equal(UploadMediaStatus.InvalidInput, result.Status);
    }

    [Theory]
    [InlineData("upload.exe", "image/png")]
    [InlineData("upload.png", "image/jpeg")]
    public async Task UploadMedia_RejectsMismatchedExtensionAndContentType(string fileName, string contentType)
    {
        var useCase = CreateUseCase(
            new FakeBlobStorageService(),
            new FakeMediaRepository(),
            new TestTimeProvider(Now));

        using var stream = new MemoryStream([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
        var result = await useCase.ExecuteAsync(new UploadMediaCommand(42, fileName, contentType, stream));

        Assert.Equal(UploadMediaStatus.UnsupportedMediaType, result.Status);
    }

    [Fact]
    public async Task UploadMedia_RejectsImageWithInvalidSignature()
    {
        var storage = new FakeBlobStorageService();
        var useCase = CreateUseCase(storage, new FakeMediaRepository(), new TestTimeProvider(Now));

        using var stream = new MemoryStream([1, 2, 3, 4]);
        var result = await useCase.ExecuteAsync(new UploadMediaCommand(42, "image.jpg", "image/jpeg", stream));

        Assert.Equal(UploadMediaStatus.UnsupportedMediaType, result.Status);
        Assert.Empty(storage.UploadedBlobs);
    }

    [Theory]
    [InlineData("video.mp4", "video/mp4", "isom", "video/mp4")]
    [InlineData("video.MOV", "video/quicktime", "qt  ", "video/quicktime")]
    public async Task UploadMedia_AcceptsMp4AndMovFilesAndQueuesAnalysis(
        string fileName,
        string contentType,
        string majorBrand,
        string expectedStoredContentType)
    {
        var storage = new FakeBlobStorageService();
        var repository = new FakeMediaRepository();
        var useCase = CreateUseCase(storage, repository, new TestTimeProvider(Now));

        using var stream = new MemoryStream(CreateFtypHeader(majorBrand));
        var result = await useCase.ExecuteAsync(new UploadMediaCommand(42, fileName, contentType, stream));

        Assert.Equal(UploadMediaStatus.Success, result.Status);
        Assert.Equal(expectedStoredContentType, Assert.Single(storage.UploadedBlobs).ContentType);
        Assert.True(repository.AnalysisRequested.Single());
        Assert.Equal(MediaAnalysisStatus.Pending, result.Media!.AnalysisStatus);
    }

    [Theory]
    [InlineData("video.mp4", "video/mp4", "qt  ")]
    [InlineData("video.mov", "video/quicktime", "isom")]
    public async Task UploadMedia_RejectsVideoWithMismatchedContainerSignature(
        string fileName,
        string contentType,
        string majorBrand)
    {
        var storage = new FakeBlobStorageService();
        var useCase = CreateUseCase(storage, new FakeMediaRepository(), new TestTimeProvider(Now));

        using var stream = new MemoryStream(CreateFtypHeader(majorBrand));
        var result = await useCase.ExecuteAsync(new UploadMediaCommand(42, fileName, contentType, stream));

        Assert.Equal(UploadMediaStatus.UnsupportedMediaType, result.Status);
        Assert.Empty(storage.UploadedBlobs);
    }

    [Fact]
    public async Task UploadMedia_RejectsIncompleteOrOutOfRangeCoordinates()
    {
        var storage = new FakeBlobStorageService();
        var useCase = CreateUseCase(storage, new FakeMediaRepository(), new TestTimeProvider(Now));

        using var stream = new MemoryStream([0xFF, 0xD8, 0xFF]);
        var incompleteResult = await useCase.ExecuteAsync(new UploadMediaCommand(
            42, "image.jpg", "image/jpeg", stream, Latitude: 52.0m));

        using var secondStream = new MemoryStream([0xFF, 0xD8, 0xFF]);
        var outOfRangeResult = await useCase.ExecuteAsync(new UploadMediaCommand(
            42, "image.jpg", "image/jpeg", secondStream, Latitude: 91.0m, Longitude: 0m));

        Assert.Equal(UploadMediaStatus.InvalidInput, incompleteResult.Status);
        Assert.Equal(UploadMediaStatus.InvalidInput, outOfRangeResult.Status);
        Assert.Empty(storage.UploadedBlobs);
    }

    [Fact]
    public async Task UploadMedia_RemovesUploadedBlobWhenDatabaseWriteFails()
    {
        var storage = new FakeBlobStorageService();
        var repository = new FakeMediaRepository { ThrowOnAdd = true };
        var useCase = CreateUseCase(storage, repository, new TestTimeProvider(Now));

        using var stream = new MemoryStream([0xFF, 0xD8, 0xFF]);

        await Assert.ThrowsAsync<InvalidOperationException>(() =>
            useCase.ExecuteAsync(new UploadMediaCommand(42, "image.jpg", "image/jpeg", stream)));

        Assert.Single(storage.UploadedBlobs);
        Assert.Equal(storage.UploadedBlobs[0].Name, Assert.Single(storage.DeletedBlobs));
    }

    [Fact]
    public async Task UploadMedia_DoesNotExposeStorageExceptionDetails()
    {
        var storage = new FakeBlobStorageService
        {
            UploadException = new InvalidOperationException("internal storage endpoint")
        };
        var useCase = CreateUseCase(storage, new FakeMediaRepository(), new TestTimeProvider(Now));

        using var stream = new MemoryStream([0xFF, 0xD8, 0xFF]);
        var result = await useCase.ExecuteAsync(new UploadMediaCommand(42, "image.jpg", "image/jpeg", stream));

        Assert.Equal(UploadMediaStatus.StorageFailure, result.Status);
        Assert.DoesNotContain("internal storage endpoint", result.ErrorMessage);
    }

    [Fact]
    public async Task UploadMedia_PropagatesStorageCancellation()
    {
        var storage = new FakeBlobStorageService
        {
            UploadException = new OperationCanceledException()
        };
        var useCase = CreateUseCase(storage, new FakeMediaRepository(), new TestTimeProvider(Now));

        using var stream = new MemoryStream([0xFF, 0xD8, 0xFF]);

        await Assert.ThrowsAnyAsync<OperationCanceledException>(() =>
            useCase.ExecuteAsync(new UploadMediaCommand(42, "image.jpg", "image/jpeg", stream)));
    }

    [Fact]
    public async Task UploadMedia_RejectsFilesLargerThan400MbBeforeReadingContent()
    {
        var storage = new FakeBlobStorageService();
        var repository = new FakeMediaRepository();
        var useCase = CreateUseCase(storage, repository, new TestTimeProvider(Now));

        using var stream = new OversizedStream();
        var result = await useCase.ExecuteAsync(new UploadMediaCommand(42, "large.jpg", "image/jpeg", stream));

        Assert.Equal(UploadMediaStatus.InvalidInput, result.Status);
        Assert.Empty(storage.UploadedBlobs);
        Assert.Empty(repository.AddedMedia);
    }

    [Fact]
    public async Task UploadMedia_RejectsVideosLongerThanFiveMinutesBeforeStorage()
    {
        var storage = new FakeBlobStorageService();
        var repository = new FakeMediaRepository();
        var durationReader = new FakeVideoDurationReader(TimeSpan.FromMinutes(5).Add(TimeSpan.FromMilliseconds(1)));
        var useCase = CreateUseCase(storage, repository, new TestTimeProvider(Now), durationReader);

        using var stream = new MemoryStream(CreateFtypHeader("isom"));
        var result = await useCase.ExecuteAsync(new UploadMediaCommand(42, "long.mp4", "video/mp4", stream));

        Assert.Equal(UploadMediaStatus.InvalidInput, result.Status);
        Assert.Empty(storage.UploadedBlobs);
        Assert.Empty(repository.AddedMedia);
    }

    [Fact]
    public async Task UploadMedia_AcceptsVideoExactlyFiveMinutesLong()
    {
        var storage = new FakeBlobStorageService();
        var repository = new FakeMediaRepository();
        var durationReader = new FakeVideoDurationReader(TimeSpan.FromMinutes(5));
        var useCase = CreateUseCase(storage, repository, new TestTimeProvider(Now), durationReader);

        using var stream = new MemoryStream(CreateFtypHeader("isom"));
        var result = await useCase.ExecuteAsync(new UploadMediaCommand(42, "limit.mp4", "video/mp4", stream));

        Assert.Equal(UploadMediaStatus.Success, result.Status);
        Assert.Single(storage.UploadedBlobs);
        Assert.Single(repository.AddedMedia);
    }

    [Fact]
    public async Task UploadMedia_RejectsUploadThatWouldExceedUserStorageLimit()
    {
        var storage = new FakeBlobStorageService();
        var repository = new FakeMediaRepository
        {
            StorageUsageBytes = MediaUploadLimits.MaxUserStorageBytes - 3
        };
        var useCase = CreateUseCase(storage, repository, new TestTimeProvider(Now));

        using var stream = new MemoryStream([0xFF, 0xD8, 0xFF, 0x00]);
        var result = await useCase.ExecuteAsync(new UploadMediaCommand(42, "last.jpg", "image/jpeg", stream));

        Assert.Equal(UploadMediaStatus.QuotaExceeded, result.Status);
        Assert.Empty(storage.UploadedBlobs);
        Assert.Empty(repository.AddedMedia);
    }

    [Fact]
    public async Task UploadMedia_MeasuresExistingBlobsBeforeCheckingStorageLimit()
    {
        var storage = new FakeBlobStorageService
        {
            BlobSizes = new Dictionary<string, long?> { ["media/42/existing.jpg"] = 100 }
        };
        var repository = new FakeMediaRepository
        {
            MediaWithoutSize = [new UserMediaSizeRecord(10, "media/42/existing.jpg")],
            StorageUsageBytes = MediaUploadLimits.MaxUserStorageBytes - 3
        };
        var useCase = CreateUseCase(storage, repository, new TestTimeProvider(Now));

        using var stream = new MemoryStream([0xFF, 0xD8, 0xFF, 0x00]);
        var result = await useCase.ExecuteAsync(new UploadMediaCommand(42, "last.jpg", "image/jpeg", stream));

        Assert.Equal(UploadMediaStatus.QuotaExceeded, result.Status);
        Assert.Equal((10, 100L), Assert.Single(repository.MeasuredMediaSizes));
        Assert.Empty(storage.UploadedBlobs);
    }

    [Fact]
    public async Task UploadMedia_RemovesBlobWhenConcurrentUploadUsesRemainingQuota()
    {
        var storage = new FakeBlobStorageService();
        var repository = new FakeMediaRepository { ThrowQuotaOnAdd = true };
        var useCase = CreateUseCase(storage, repository, new TestTimeProvider(Now));

        using var stream = new MemoryStream([0xFF, 0xD8, 0xFF, 0x00]);
        var result = await useCase.ExecuteAsync(new UploadMediaCommand(42, "last.jpg", "image/jpeg", stream));

        Assert.Equal(UploadMediaStatus.QuotaExceeded, result.Status);
        Assert.Single(storage.UploadedBlobs);
        Assert.Equal(storage.UploadedBlobs[0].Name, Assert.Single(storage.DeletedBlobs));
    }

    private static UploadMedia CreateUseCase(
        FakeBlobStorageService storage,
        FakeMediaRepository repository,
        TimeProvider timeProvider,
        FakeVideoDurationReader? durationReader = null) =>
        new(
            storage,
            repository,
            durationReader ?? new FakeVideoDurationReader(TimeSpan.FromMinutes(1)),
            timeProvider,
            NullLogger<UploadMedia>.Instance);

    private sealed class FakeVideoDurationReader(TimeSpan duration) : IVideoDurationReader
    {
        public Task<TimeSpan> ReadDurationAsync(
            Stream videoStream,
            CancellationToken cancellationToken = default) =>
            Task.FromResult(duration);
    }

    private sealed class OversizedStream : Stream
    {
        public override bool CanRead => true;
        public override bool CanSeek => true;
        public override bool CanWrite => false;
        public override long Length => MediaUploadLimits.MaxFileSizeBytes + 1;
        public override long Position { get; set; }

        public override int Read(byte[] buffer, int offset, int count) => 0;
        public override long Seek(long offset, SeekOrigin origin) => throw new NotSupportedException();
        public override void SetLength(long value) => throw new NotSupportedException();
        public override void Write(byte[] buffer, int offset, int count) => throw new NotSupportedException();
        public override void Flush() => throw new NotSupportedException();
    }

    private sealed class TestTimeProvider(DateTimeOffset now) : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => now;
    }

    private static byte[] CreateFtypHeader(string majorBrand)
    {
        var brand = Encoding.ASCII.GetBytes(majorBrand);
        Assert.Equal(4, brand.Length);
        return [0, 0, 0, 16, (byte)'f', (byte)'t', (byte)'y', (byte)'p', .. brand, 0, 0, 0, 0];
    }

    private sealed class FakeBlobStorageService : IBlobStorageService
    {
        public List<(string Name, string ContentType)> UploadedBlobs { get; } = [];
        public List<string> DeletedBlobs { get; } = [];
        public Exception? UploadException { get; init; }
        public IReadOnlyDictionary<string, long?> BlobSizes { get; init; } = new Dictionary<string, long?>();

        public Task<string> UploadBlobAsync(string blobName, Stream content, string contentType, CancellationToken cancellationToken = default)
        {
            UploadedBlobs.Add((blobName, contentType));
            if (UploadException is not null)
            {
                return Task.FromException<string>(UploadException);
            }

            return Task.FromResult($"https://fakeblob.core.windows.net/rejka-media/{blobName}");
        }

        public string GenerateSasUri(string blobName, TimeSpan validFor)
        {
            return $"https://fakeblob.core.windows.net/rejka-media/{blobName}?sig=fakeSasToken";
        }

        public Task<long?> GetBlobSizeAsync(string blobName, CancellationToken cancellationToken = default) =>
            Task.FromResult(BlobSizes.GetValueOrDefault(blobName));

        public Task DeleteBlobAsync(string blobName, CancellationToken cancellationToken = default)
        {
            DeletedBlobs.Add(blobName);
            return Task.CompletedTask;
        }

        public Task<Stream> DownloadBlobAsync(string blobName, CancellationToken cancellationToken = default)
        {
            return Task.FromResult<Stream>(new MemoryStream());
        }
    }

    private sealed class FakeMediaRepository : IMediaRepository
    {
        private int _currentId = 0;
        public bool ThrowOnAdd { get; init; }
        public bool ThrowQuotaOnAdd { get; init; }
        public long StorageUsageBytes { get; init; }
        public IReadOnlyList<UserMediaSizeRecord> MediaWithoutSize { get; init; } = [];
        public List<MediaFile> AddedMedia { get; } = [];
        public List<long> AddedFileSizes { get; } = [];
        public List<(int MediaId, long SizeBytes)> MeasuredMediaSizes { get; } = [];
        public List<(int MediaId, string Action, DateTimeOffset OccurredAt)> ActivityRecords { get; } = [];
        public List<bool> AnalysisRequested { get; } = [];

        public Task<int> AddWithActivityRecordAsync(
            MediaFile media,
            string action,
            DateTimeOffset occurredAt,
            long fileSizeBytes,
            bool enqueueMediaAnalysis = false,
            CancellationToken cancellationToken = default)
        {
            if (ThrowQuotaOnAdd)
            {
                return Task.FromException<int>(new MediaStorageLimitExceededException());
            }

            if (ThrowOnAdd)
            {
                return Task.FromException<int>(new InvalidOperationException("Database write failed."));
            }

            _currentId++;
            media.SetId(_currentId);
            AddedMedia.Add(media);
            AddedFileSizes.Add(fileSizeBytes);
            ActivityRecords.Add((_currentId, action, occurredAt));
            AnalysisRequested.Add(enqueueMediaAnalysis);
            return Task.FromResult(_currentId);
        }

        public Task<IReadOnlyList<UserMediaSizeRecord>> GetMediaWithoutSizeAsync(
            int userId,
            CancellationToken cancellationToken = default) =>
            Task.FromResult(MediaWithoutSize);

        public Task SetMediaSizeAsync(
            int mediaId,
            long fileSizeBytes,
            CancellationToken cancellationToken = default)
        {
            MeasuredMediaSizes.Add((mediaId, fileSizeBytes));
            return Task.CompletedTask;
        }

        public Task<long> GetStorageUsageByUserAsync(
            int userId,
            CancellationToken cancellationToken = default) =>
            Task.FromResult(StorageUsageBytes);

        public Task<MediaFile?> GetByIdAsync(int mediaId, CancellationToken cancellationToken = default)
        {
            return Task.FromResult(AddedMedia.Find(m => m.Id == mediaId));
        }

        public Task<IReadOnlyList<MediaFile>> GetByUserAsync(
            int userId,
            int page,
            int pageSize,
            CancellationToken cancellationToken = default)
        {
            var result = AddedMedia.Where(m => m.UserId == userId).Skip((page - 1) * pageSize).Take(pageSize).ToArray();
            return Task.FromResult<IReadOnlyList<MediaFile>>(result);
        }

        public Task<int> CountByUserAsync(int userId, CancellationToken cancellationToken = default)
        {
            return Task.FromResult(AddedMedia.Count(m => m.UserId == userId));
        }

        public Task<MediaSearchPage> SearchByUserAsync(
            int userId,
            MediaSearchQuery query,
            CancellationToken cancellationToken = default)
        {
            return Task.FromResult(new MediaSearchPage([], 0));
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
            var media = AddedMedia.Find(m => m.Id == mediaId && m.UserId == userId);
            if (media == null)
            {
                return Task.FromResult(false);
            }

            Location? location = latitude.HasValue && longitude.HasValue
                ? new Location(latitude.Value, longitude.Value)
                : null;
            media.UpdateMetadata(fileName, comment, recordedAt, location?.Id, location);
            return Task.FromResult(true);
        }

        public Task<bool> DeleteAsync(
            int mediaId,
            int userId,
            DateTimeOffset deletedAt,
            CancellationToken cancellationToken = default)
        {
            var media = AddedMedia.Find(m => m.Id == mediaId && m.UserId == userId);
            if (media == null)
            {
                return Task.FromResult(false);
            }

            return Task.FromResult(media.ChangeState(FileState.Deleted));
        }

        public Task<IReadOnlyDictionary<int, IReadOnlyList<string>>> GetRegistrationsByMediaIdsAsync(
            IReadOnlyCollection<int> mediaIds,
            CancellationToken cancellationToken = default)
        {
            return Task.FromResult<IReadOnlyDictionary<int, IReadOnlyList<string>>>(new Dictionary<int, IReadOnlyList<string>>());
        }

        public Task<IReadOnlyDictionary<int, IReadOnlyList<MediaRatingRecord>>> GetRatingsByMediaIdsAsync(
            IReadOnlyCollection<int> mediaIds,
            CancellationToken cancellationToken = default)
        {
            return Task.FromResult<IReadOnlyDictionary<int, IReadOnlyList<MediaRatingRecord>>>(
                new Dictionary<int, IReadOnlyList<MediaRatingRecord>>());
        }
    }
}
