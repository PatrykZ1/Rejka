using System.Diagnostics;
using System.Globalization;

namespace backend.Infrastructure.Analysis;

internal static class FfmpegVideoProbe
{
    public static async Task<TimeSpan> ReadDurationAsync(
        string videoPath,
        CancellationToken cancellationToken = default)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(videoPath);

        var startInfo = new ProcessStartInfo
        {
            FileName = "ffprobe",
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardOutput = true,
            RedirectStandardError = true
        };
        startInfo.ArgumentList.Add("-v");
        startInfo.ArgumentList.Add("error");
        startInfo.ArgumentList.Add("-show_entries");
        startInfo.ArgumentList.Add("format=duration");
        startInfo.ArgumentList.Add("-of");
        startInfo.ArgumentList.Add("default=noprint_wrappers=1:nokey=1");
        startInfo.ArgumentList.Add(videoPath);

        using var process = new Process { StartInfo = startInfo };
        if (!process.Start())
        {
            throw new InvalidOperationException("FFprobe could not be started.");
        }

        var standardOutputTask = process.StandardOutput.ReadToEndAsync();
        var standardErrorTask = process.StandardError.ReadToEndAsync();
        try
        {
            await process.WaitForExitAsync(cancellationToken);
            var standardOutput = await standardOutputTask;
            var standardError = await standardErrorTask;
            if (process.ExitCode != 0)
            {
                throw new InvalidDataException(
                    $"FFprobe could not read video metadata (exit code {process.ExitCode}): {standardError.Trim()}");
            }

            if (!double.TryParse(
                standardOutput.Trim(),
                NumberStyles.Float,
                CultureInfo.InvariantCulture,
                out var seconds)
                || !double.IsFinite(seconds)
                || seconds <= 0)
            {
                throw new InvalidDataException("FFprobe returned an invalid video duration.");
            }

            return TimeSpan.FromSeconds(seconds);
        }
        catch
        {
            if (!process.HasExited)
            {
                process.Kill(entireProcessTree: true);
                await process.WaitForExitAsync(CancellationToken.None);
            }

            throw;
        }
    }
}
