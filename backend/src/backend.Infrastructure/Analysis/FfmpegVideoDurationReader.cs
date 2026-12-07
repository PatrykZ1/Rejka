using backend.Application.Interfaces.Analysis;

namespace backend.Infrastructure.Analysis;

public sealed class FfmpegVideoDurationReader : IVideoDurationReader
{
    private const int CopyBufferSize = 64 * 1024;

    public async Task<TimeSpan> ReadDurationAsync(
        Stream videoStream,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(videoStream);
        if (!videoStream.CanRead || !videoStream.CanSeek)
        {
            throw new ArgumentException("The video stream must be readable and seekable.", nameof(videoStream));
        }

        var originalPosition = videoStream.Position;
        var tempPath = Path.Combine(Path.GetTempPath(), $"rejka-video-{Guid.NewGuid():N}.tmp");
        try
        {
            videoStream.Position = 0;
            await using (var tempFile = new FileStream(
                tempPath,
                FileMode.CreateNew,
                FileAccess.Write,
                FileShare.None,
                CopyBufferSize,
                FileOptions.Asynchronous | FileOptions.SequentialScan))
            {
                await videoStream.CopyToAsync(tempFile, CopyBufferSize, cancellationToken);
            }

            return await FfmpegVideoProbe.ReadDurationAsync(tempPath, cancellationToken);
        }
        finally
        {
            try
            {
                videoStream.Position = originalPosition;
            }
            finally
            {
                File.Delete(tempPath);
            }
        }
    }
}
