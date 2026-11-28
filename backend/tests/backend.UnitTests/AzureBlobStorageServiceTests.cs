using backend.Infrastructure.Storage;
using Microsoft.Extensions.Options;

namespace backend.UnitTests;

public sealed class AzureBlobStorageServiceTests
{
    [Fact]
    public void GenerateSasUri_UsesPublicEndpointAndPreservesSasParameters()
    {
        var accountKey = Convert.ToBase64String(new byte[32]);
        var service = new AzureBlobStorageService(Options.Create(new BlobStorageOptions
        {
            ConnectionString = $"DefaultEndpointsProtocol=http;AccountName=devstoreaccount1;AccountKey={accountKey};BlobEndpoint=http://blob:10000/devstoreaccount1;",
            ContainerName = "rejka-media",
            PublicEndpoint = "http://localhost:10000"
        }));

        var uri = new Uri(service.GenerateSasUri("media/2/photo.jpg", TimeSpan.FromHours(24)));

        Assert.Equal("localhost", uri.Host);
        Assert.Equal(10000, uri.Port);
        Assert.Contains("/devstoreaccount1/rejka-media/media/2/photo.jpg", uri.AbsolutePath);
        Assert.Contains("sig=", uri.Query);
    }
}
