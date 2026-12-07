using Azure.Storage.Blobs;
using Azure.Storage.Blobs.Models;
using Azure.Storage.Sas;
using Azure;
using backend.Application.Interfaces.Storage;
using Microsoft.Extensions.Options;

namespace backend.Infrastructure.Storage;

public sealed class AzureBlobStorageService : IBlobStorageService
{
    private readonly BlobStorageOptions _options;
    private readonly BlobServiceClient _blobServiceClient;
    private readonly BlobContainerClient _containerClient;

    public AzureBlobStorageService(IOptions<BlobStorageOptions> options)
    {
        _options = options.Value;
        if (string.IsNullOrWhiteSpace(_options.ConnectionString))
        {
            throw new InvalidOperationException("BlobStorage:ConnectionString is required.");
        }

        _blobServiceClient = new BlobServiceClient(_options.ConnectionString);
        _containerClient = _blobServiceClient.GetBlobContainerClient(_options.ContainerName);
    }

    public async Task<string> UploadBlobAsync(
        string blobName,
        Stream content,
        string contentType,
        CancellationToken cancellationToken = default)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(blobName);
        ArgumentNullException.ThrowIfNull(content);

        await _containerClient.CreateIfNotExistsAsync(PublicAccessType.None, cancellationToken: cancellationToken);

        var blobClient = _containerClient.GetBlobClient(blobName);

        var uploadOptions = new BlobUploadOptions
        {
            HttpHeaders = new BlobHttpHeaders
            {
                ContentType = contentType
            }
        };

        if (content.CanSeek)
        {
            content.Position = 0;
        }

        await blobClient.UploadAsync(content, uploadOptions, cancellationToken);
        return ToPublicEndpoint(blobClient.Uri).ToString();
    }

    public string GenerateSasUri(string blobName, TimeSpan validFor)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(blobName);

        var blobClient = _containerClient.GetBlobClient(blobName);

        if (blobClient.CanGenerateSasUri)
        {
            var sasBuilder = new BlobSasBuilder
            {
                BlobContainerName = _options.ContainerName,
                BlobName = blobName,
                Resource = "b",
                ExpiresOn = DateTimeOffset.UtcNow.Add(validFor)
            };
            sasBuilder.SetPermissions(BlobSasPermissions.Read);

            return ToPublicEndpoint(blobClient.GenerateSasUri(sasBuilder)).ToString();
        }

        return ToPublicEndpoint(blobClient.Uri).ToString();
    }

    public async Task<Stream> DownloadBlobAsync(
        string blobName,
        CancellationToken cancellationToken = default)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(blobName);

        var blobClient = _containerClient.GetBlobClient(blobName);
        var response = await blobClient.DownloadStreamingAsync(cancellationToken: cancellationToken);
        return response.Value.Content;
    }

    public async Task<long?> GetBlobSizeAsync(
        string blobName,
        CancellationToken cancellationToken = default)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(blobName);

        var blobClient = _containerClient.GetBlobClient(blobName);
        try
        {
            var response = await blobClient.GetPropertiesAsync(cancellationToken: cancellationToken);
            return response.Value.ContentLength;
        }
        catch (RequestFailedException exception) when (exception.Status == 404)
        {
            return null;
        }
    }

    public async Task DeleteBlobAsync(string blobName, CancellationToken cancellationToken = default)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(blobName);

        var blobClient = _containerClient.GetBlobClient(blobName);
        await blobClient.DeleteIfExistsAsync(DeleteSnapshotsOption.IncludeSnapshots, cancellationToken: cancellationToken);
    }

    private Uri ToPublicEndpoint(Uri blobUri)
    {
        if (string.IsNullOrWhiteSpace(_options.PublicEndpoint))
        {
            return blobUri;
        }

        if (!Uri.TryCreate(_options.PublicEndpoint, UriKind.Absolute, out var publicEndpoint)
            || publicEndpoint.AbsolutePath != "/"
            || !string.IsNullOrEmpty(publicEndpoint.Query)
            || !string.IsNullOrEmpty(publicEndpoint.Fragment))
        {
            throw new InvalidOperationException("BlobStorage:PublicEndpoint must be an absolute endpoint URL without a path or query.");
        }

        var uriBuilder = new UriBuilder(blobUri)
        {
            Scheme = publicEndpoint.Scheme,
            Host = publicEndpoint.Host,
            Port = publicEndpoint.IsDefaultPort ? -1 : publicEndpoint.Port
        };
        return uriBuilder.Uri;
    }
}
