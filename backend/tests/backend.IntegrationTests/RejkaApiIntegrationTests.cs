using System.Globalization;
using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;

[assembly: CollectionBehavior(DisableTestParallelization = true)]

namespace backend.IntegrationTests;

public sealed class RejkaApiIntegrationTests
{
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private static readonly byte[] OnePixelPng = Convert.FromBase64String(
        "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/lS8AAAAASUVORK5CYII=");

    [Fact]
    [Trait("Category", "Integration")]
    public async Task HealthEndpoint_ReportsDatabaseConnected()
    {
        using var client = CreateApiClient();
        using var response = await client.GetAsync("Health");
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);

        var health = await response.Content.ReadFromJsonAsync<HealthResponse>(JsonOptions);
        Assert.NotNull(health);
        Assert.Equal("Healthy", health.Status);
        Assert.Equal("Connected", health.Database);
    }

    [Fact]
    [Trait("Category", "Integration")]
    public async Task Register_RejectsInvalidInput()
    {
        using var client = CreateApiClient();
        using var response = await client.PostAsJsonAsync(
            "account/register",
            new RegisterRequest("invalid", "not-an-email", "short"));

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }

    [Fact]
    [Trait("Category", "Integration")]
    public async Task Register_RejectsDuplicateEmail()
    {
        using var client = CreateApiClient();
        var user = await RegisterUserAsync(client);

        using var response = await client.PostAsJsonAsync(
            "account/register",
            new RegisterRequest(user.Username, user.Email, user.Password));

        Assert.Equal(HttpStatusCode.Conflict, response.StatusCode);
    }

    [Fact]
    [Trait("Category", "Integration")]
    public async Task Login_RejectsInvalidPassword()
    {
        using var client = CreateApiClient();
        var user = await RegisterUserAsync(client);

        using var response = await client.PostAsJsonAsync(
            "account/login",
            new LoginRequest(user.Email, "wrong-password"));

        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Fact]
    [Trait("Category", "Integration")]
    public async Task Refresh_RotatesRefreshTokenAndRejectsReuse()
    {
        using var client = CreateApiClient();
        var user = await RegisterUserAsync(client);
        var tokens = await LoginAsync(client, user);

        using var refreshResponse = await client.PostAsJsonAsync(
            "account/refresh",
            new RefreshTokenRequest(tokens.RefreshToken));
        Assert.Equal(HttpStatusCode.OK, refreshResponse.StatusCode);

        var replacement = await refreshResponse.Content.ReadFromJsonAsync<LoginResponse>(JsonOptions);
        Assert.NotNull(replacement);
        Assert.NotEqual(tokens.RefreshToken, replacement.RefreshToken);
        Assert.False(string.IsNullOrWhiteSpace(replacement.AccessToken));

        using var reuseResponse = await client.PostAsJsonAsync(
            "account/refresh",
            new RefreshTokenRequest(tokens.RefreshToken));
        Assert.Equal(HttpStatusCode.Unauthorized, reuseResponse.StatusCode);
    }

    [Fact]
    [Trait("Category", "Integration")]
    public async Task Logout_RevokesRefreshToken()
    {
        using var client = CreateApiClient();
        var user = await RegisterUserAsync(client);
        var tokens = await LoginAsync(client, user);

        using var logoutResponse = await client.PostAsJsonAsync(
            "account/logout",
            new RefreshTokenRequest(tokens.RefreshToken));
        Assert.Equal(HttpStatusCode.OK, logoutResponse.StatusCode);

        using var refreshResponse = await client.PostAsJsonAsync(
            "account/refresh",
            new RefreshTokenRequest(tokens.RefreshToken));
        Assert.Equal(HttpStatusCode.Unauthorized, refreshResponse.StatusCode);
    }

    [Fact]
    [Trait("Category", "Integration")]
    public async Task MediaContent_RequiresAuthentication()
    {
        using var client = CreateApiClient();

        using var response = await client.GetAsync("media/content");

        Assert.Equal(HttpStatusCode.Unauthorized, response.StatusCode);
    }

    [Fact]
    [Trait("Category", "Integration")]
    public async Task MediaContent_RejectsInvalidPageSize()
    {
        using var client = CreateApiClient();
        await CreateAuthenticatedSessionAsync(client);

        using var response = await client.GetAsync("media/content?pageSize=101");

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
    }

    [Fact]
    [Trait("Category", "Integration")]
    public async Task MediaUpload_RejectsInvalidImageSignature()
    {
        using var client = CreateApiClient();
        await CreateAuthenticatedSessionAsync(client);
        using var form = CreateImageForm([0x00, 0x01, 0x02, 0x03], $"invalid-{Guid.NewGuid():N}.png");

        using var response = await client.PostAsync("media/upload", form);

        Assert.Equal(HttpStatusCode.UnsupportedMediaType, response.StatusCode);
    }

    [Fact]
    [Trait("Category", "Integration")]
    public async Task MediaUpload_PersistsMetadataAndBlobContent()
    {
        using var client = CreateApiClient();
        await CreateAuthenticatedSessionAsync(client);
        int? mediaId = null;

        try
        {
            var uploaded = await UploadImageAsync(client);
            mediaId = uploaded.Media.Id;

            Assert.True(uploaded.Media.Id > 0);
            Assert.Equal(uploaded.FileName, uploaded.Media.FileName);
            Assert.Equal("Integration upload", uploaded.Media.Comment);
            Assert.Equal(52.2297m, uploaded.Media.Latitude);
            Assert.Equal(21.0122m, uploaded.Media.Longitude);

            var listed = await GetMediaByFileNameAsync(client, uploaded.FileName);
            var persisted = Assert.Single(listed.Items);
            Assert.Equal(uploaded.Media.Id, persisted.Id);
            Assert.Equal(uploaded.FileName, persisted.FileName);
            Assert.Equal("Integration upload", persisted.Comment);

            using var blobClient = new HttpClient { Timeout = TimeSpan.FromSeconds(30) };
            using var blobResponse = await blobClient.GetAsync(uploaded.BlobUrl);
            Assert.Equal(HttpStatusCode.OK, blobResponse.StatusCode);
            Assert.Equal(OnePixelPng, await blobResponse.Content.ReadAsByteArrayAsync());
        }
        finally
        {
            await DeleteMediaIfExistsAsync(client, mediaId);
        }
    }

    [Fact]
    [Trait("Category", "Integration")]
    public async Task MediaUpdate_PersistsMetadataChanges()
    {
        using var client = CreateApiClient();
        await CreateAuthenticatedSessionAsync(client);
        int? mediaId = null;

        try
        {
            var uploaded = await UploadImageAsync(client);
            mediaId = uploaded.Media.Id;
            var updatedFileName = $"updated-{Guid.NewGuid():N}.png";
            var recordedAt = DateTimeOffset.Parse("2026-03-04T05:06:07Z", CultureInfo.InvariantCulture);

            using var updateResponse = await client.PatchAsJsonAsync(
                $"media/content/{uploaded.Media.Id}",
                new
                {
                    fileName = updatedFileName,
                    comment = "Updated by integration test",
                    recordedAt,
                    latitude = 40.7128m,
                    longitude = -74.0060m,
                    registrations = new[] { "bia1234", "kr9876a", "unrated1" },
                    ratings = new[]
                    {
                        new { registration = "bia1234", rating = 7 },
                        new { registration = "kr9876a", rating = 9 }
                    }
                });
            Assert.Equal(HttpStatusCode.OK, updateResponse.StatusCode);

            var updated = await updateResponse.Content.ReadFromJsonAsync<MediaResponse>(JsonOptions);
            Assert.NotNull(updated);
            Assert.Equal(updatedFileName, updated.FileName);
            Assert.Equal("Updated by integration test", updated.Comment);
            Assert.Equal(40.7128m, updated.Latitude);
            Assert.Equal(-74.0060m, updated.Longitude);
            Assert.Equal(recordedAt, DateTimeOffset.Parse(updated.RecordedAt!, CultureInfo.InvariantCulture));
            Assert.Equal(new[] { "BIA1234", "KR9876A", "UNRATED1" }, updated.Registrations);
            Assert.Equal(
                new[] { new RatingResponse("BIA1234", 7), new RatingResponse("KR9876A", 9) },
                updated.Ratings);

            using var removalResponse = await client.PatchAsJsonAsync(
                $"media/content/{uploaded.Media.Id}",
                new
                {
                    registrations = new[] { "kr9876a", "unrated1" },
                    removedRegistrations = new[] { "bia1234" }
                });
            Assert.Equal(HttpStatusCode.OK, removalResponse.StatusCode);

            var afterRemoval = await removalResponse.Content.ReadFromJsonAsync<MediaResponse>(JsonOptions);
            Assert.NotNull(afterRemoval);
            Assert.Equal(new[] { "KR9876A", "UNRATED1" }, afterRemoval.Registrations);
            Assert.Equal(new[] { new RatingResponse("KR9876A", 9) }, afterRemoval.Ratings);

            var listed = await GetMediaByFileNameAsync(client, updatedFileName);
            var persisted = Assert.Single(listed.Items);
            Assert.Equal(updated.Id, persisted.Id);
            Assert.Equal(updatedFileName, persisted.FileName);
            Assert.Equal("Updated by integration test", persisted.Comment);
            Assert.Equal(afterRemoval.Ratings, persisted.Ratings);
        }
        finally
        {
            await DeleteMediaIfExistsAsync(client, mediaId);
        }
    }

    [Fact]
    [Trait("Category", "Integration")]
    public async Task MediaAccess_RejectsAnotherUsersMedia()
    {
        using var ownerClient = CreateApiClient();
        await CreateAuthenticatedSessionAsync(ownerClient);
        int? mediaId = null;

        try
        {
            var uploaded = await UploadImageAsync(ownerClient);
            mediaId = uploaded.Media.Id;

            using var otherUserClient = CreateApiClient();
            await CreateAuthenticatedSessionAsync(otherUserClient);
            using var response = await otherUserClient.GetAsync($"media/content/{uploaded.Media.Id}");

            Assert.Equal(HttpStatusCode.Forbidden, response.StatusCode);
        }
        finally
        {
            await DeleteMediaIfExistsAsync(ownerClient, mediaId);
        }
    }

    [Fact]
    [Trait("Category", "Integration")]
    public async Task MediaDelete_RemovesBlobAndHidesMediaFromListing()
    {
        using var client = CreateApiClient();
        await CreateAuthenticatedSessionAsync(client);
        using var blobClient = new HttpClient { Timeout = TimeSpan.FromSeconds(30) };
        int? mediaId = null;

        try
        {
            var uploaded = await UploadImageAsync(client);
            mediaId = uploaded.Media.Id;

            using var deleteResponse = await client.DeleteAsync($"media/content/{uploaded.Media.Id}");
            Assert.Equal(HttpStatusCode.NoContent, deleteResponse.StatusCode);
            mediaId = null;

            using var blobResponse = await blobClient.GetAsync(uploaded.BlobUrl);
            Assert.Equal(HttpStatusCode.NotFound, blobResponse.StatusCode);

            var listed = await GetMediaByFileNameAsync(client, uploaded.FileName);
            Assert.Empty(listed.Items);
        }
        finally
        {
            await DeleteMediaIfExistsAsync(client, mediaId);
        }
    }

    private static HttpClient CreateApiClient()
    {
        var baseAddress = Environment.GetEnvironmentVariable("REJKA_API_BASE_URL")
            ?? "http://localhost:8080/";
        if (!Uri.TryCreate(baseAddress, UriKind.Absolute, out var apiUri)
            || apiUri.Scheme is not ("http" or "https"))
        {
            throw new InvalidOperationException(
                "REJKA_API_BASE_URL must be an absolute HTTP or HTTPS URL.");
        }

        return new HttpClient
        {
            BaseAddress = apiUri,
            Timeout = TimeSpan.FromSeconds(30)
        };
    }

    private static async Task<TestUser> RegisterUserAsync(HttpClient client)
    {
        var uniqueId = Guid.NewGuid().ToString("N");
        var user = new TestUser(
            $"integration-{uniqueId}",
            $"integration-{uniqueId}@example.com",
            "Integration-test-123!");

        using var response = await client.PostAsJsonAsync(
            "account/register",
            new RegisterRequest(user.Username, user.Email, user.Password));
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        return user;
    }

    private static async Task<LoginResponse> LoginAsync(HttpClient client, TestUser user)
    {
        using var response = await client.PostAsJsonAsync(
            "account/login",
            new LoginRequest(user.Email, user.Password));
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);

        var tokens = await response.Content.ReadFromJsonAsync<LoginResponse>(JsonOptions);
        Assert.NotNull(tokens);
        Assert.False(string.IsNullOrWhiteSpace(tokens.AccessToken));
        Assert.False(string.IsNullOrWhiteSpace(tokens.RefreshToken));
        return tokens;
    }

    private static async Task<LoginResponse> CreateAuthenticatedSessionAsync(HttpClient client)
    {
        var user = await RegisterUserAsync(client);
        var tokens = await LoginAsync(client, user);
        client.DefaultRequestHeaders.Authorization =
            new AuthenticationHeaderValue("Bearer", tokens.AccessToken);
        return tokens;
    }

    private static MultipartFormDataContent CreateImageForm(byte[] content, string fileName)
    {
        var form = new MultipartFormDataContent();
        var imageContent = new ByteArrayContent(content);
        imageContent.Headers.ContentType = new MediaTypeHeaderValue("image/png");
        form.Add(imageContent, "File", fileName);
        form.Add(new StringContent(52.2297m.ToString(CultureInfo.InvariantCulture)), "Latitude");
        form.Add(new StringContent(21.0122m.ToString(CultureInfo.InvariantCulture)), "Longitude");
        form.Add(new StringContent("Integration upload"), "Comment");
        return form;
    }

    private static async Task<UploadedImage> UploadImageAsync(HttpClient client)
    {
        var fileName = $"integration-{Guid.NewGuid():N}.png";
        using var form = CreateImageForm(OnePixelPng, fileName);
        using var response = await client.PostAsync("media/upload", form);
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);

        var media = await response.Content.ReadFromJsonAsync<MediaResponse>(JsonOptions);
        Assert.NotNull(media);
        if (!Uri.TryCreate(media.Url, UriKind.Absolute, out var blobUrl))
        {
            throw new InvalidOperationException("The upload response did not contain an absolute blob URL.");
        }

        return new UploadedImage(media, fileName, blobUrl);
    }

    private static async Task<MediaPageResponse> GetMediaByFileNameAsync(HttpClient client, string fileName)
    {
        using var response = await client.GetAsync($"media/content?fileName={Uri.EscapeDataString(fileName)}");
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);

        var page = await response.Content.ReadFromJsonAsync<MediaPageResponse>(JsonOptions);
        Assert.NotNull(page);
        return page;
    }

    private static async Task DeleteMediaIfExistsAsync(HttpClient client, int? mediaId)
    {
        if (!mediaId.HasValue)
        {
            return;
        }

        using var response = await client.DeleteAsync($"media/content/{mediaId.Value}");
        Assert.True(
            response.StatusCode is HttpStatusCode.NoContent or HttpStatusCode.NotFound,
            $"Failed to clean up integration-test media (HTTP {(int)response.StatusCode}).");
    }

    private sealed record HealthResponse(string Status, string Database);
    private sealed record RegisterRequest(string Username, string Email, string Password);
    private sealed record LoginRequest(string Email, string Password);
    private sealed record RefreshTokenRequest(string RefreshToken);
    private sealed record LoginResponse(string AccessToken, string RefreshToken);
    private sealed record TestUser(string Username, string Email, string Password);
    private sealed record UploadedImage(MediaResponse Media, string FileName, Uri BlobUrl);
    private sealed record MediaResponse(
        int Id,
        string? Url,
        string FileName,
        decimal? Latitude,
        decimal? Longitude,
        string Comment,
        string? RecordedAt,
        IReadOnlyList<string> Registrations,
        IReadOnlyList<RatingResponse> Ratings);
    private sealed record RatingResponse(string Registration, int Rating);
    private sealed record MediaPageResponse(IReadOnlyList<MediaResponse> Items);
}
