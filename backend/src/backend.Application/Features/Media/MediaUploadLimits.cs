namespace backend.Application.Features.Media;

public static class MediaUploadLimits
{
    public const long MaxFileSizeBytes = 400L * 1024 * 1024;
    public const long MaxUserStorageBytes = 5L * 1024 * 1024 * 1024;
    public const long MaxRequestBodySizeBytes = MaxFileSizeBytes + 1024L * 1024;
    public static readonly TimeSpan MaxVideoDuration = TimeSpan.FromMinutes(5);
}
