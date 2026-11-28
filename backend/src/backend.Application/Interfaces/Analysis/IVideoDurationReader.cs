namespace backend.Application.Interfaces.Analysis;

public interface IVideoDurationReader
{
    Task<TimeSpan> ReadDurationAsync(Stream videoStream, CancellationToken cancellationToken = default);
}
