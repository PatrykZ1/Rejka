using System.Data;
using backend.Application.Interfaces.Registrations;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Options;

namespace backend.Infrastructure.Data;

public sealed class RegistrationRepository : IRegistrationRepository
{
    private readonly DatabaseOptions _options;

    public RegistrationRepository(IOptions<DatabaseOptions> options)
    {
        _options = options.Value;
    }

    public async Task<RegistrationPage> GetPageAsync(
        int userId,
        RegistrationQuery query,
        CancellationToken cancellationToken = default)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        var sorting = query.Sorting switch
        {
            "RECORDED_AT" => $"(SELECT MAX(m.[RecordedAt]) FROM [Rating] sr JOIN [Media] m ON m.[Id] = sr.[MediaId] WHERE sr.[RegistrationId] = r.[Id] AND m.[UserId] = @UserId AND m.[Status] <> 'DELETED') {SortDirection(query.SortingDescending)}",
            "RATING" => $"(SELECT AVG(CAST(sr.[Rating] AS FLOAT)) FROM [Rating] sr JOIN [Media] m ON m.[Id] = sr.[MediaId] WHERE sr.[RegistrationId] = r.[Id] AND m.[UserId] = @UserId AND m.[Status] <> 'DELETED') {SortDirection(query.SortingDescending)}",
            _ => $"r.[Number] {SortDirection(query.SortingDescending)}"
        };

        var sql = $"""
            WITH FilteredRegistrations AS
            (
                SELECT r.[Id], r.[Number],
                       ROW_NUMBER() OVER (ORDER BY {sorting}, r.[Number] ASC) AS [RowNumber],
                       COUNT(*) OVER () AS [TotalCount]
                FROM [Registration] r
                WHERE EXISTS
                (
                    SELECT 1
                    FROM [Rating] filterRating
                    INNER JOIN [Media] filterMedia ON filterMedia.[Id] = filterRating.[MediaId]
                    LEFT JOIN [Geography] filterLocation ON filterLocation.[Id] = filterMedia.[LocationId]
                    WHERE filterRating.[RegistrationId] = r.[Id]
                      AND filterMedia.[UserId] = @UserId
                      AND filterMedia.[Status] <> 'DELETED'
                      AND (@SearchNumber IS NULL OR r.[Number] LIKE '%' + @SearchNumber + '%')
                      AND (@RecordedFrom IS NULL OR filterMedia.[RecordedAt] >= @RecordedFrom)
                      AND (@RecordedTo IS NULL OR filterMedia.[RecordedAt] <= @RecordedTo)
                      AND (@Rating IS NULL OR filterRating.[Rating] = @Rating)
                      AND
                      (
                          @Latitude IS NULL OR
                          6371.0 * 2 * ASIN(SQRT(
                              POWER(SIN(RADIANS(CAST(filterLocation.[latitude] AS FLOAT) - @Latitude) / 2), 2) +
                              COS(RADIANS(@Latitude)) * COS(RADIANS(CAST(filterLocation.[latitude] AS FLOAT))) *
                              POWER(SIN(RADIANS(CAST(filterLocation.[longitude] AS FLOAT) - @Longitude) / 2), 2)
                          )) <= @RadiusKm
                      )
                )
            ),
            PagedRegistrations AS
            (
                SELECT [Id], [Number], [RowNumber], [TotalCount]
                FROM FilteredRegistrations
                WHERE [RowNumber] BETWEEN @FirstRow AND @LastRow
            )
            SELECT p.[TotalCount], p.[Number], m.[Id], m.[UserId], m.[MediaUrl], m.[FileName],
                   g.[latitude], g.[longitude], m.[RecordedAt], m.[UploadedAt], m.[Comment], rt.[Rating],
                   COALESCE(a.[Status], 'NOT_REQUESTED')
            FROM PagedRegistrations p
            INNER JOIN [Rating] rt ON rt.[RegistrationId] = p.[Id]
            INNER JOIN [Media] m ON m.[Id] = rt.[MediaId]
            LEFT JOIN [Geography] g ON g.[Id] = m.[LocationId]
            LEFT JOIN [MediaAnalysisJobs] a ON a.[MediaId] = m.[Id]
            WHERE m.[UserId] = @UserId AND m.[Status] <> 'DELETED'
            ORDER BY p.[RowNumber], m.[RecordedAt] DESC, m.[Id] DESC;
            """;

        await using var command = new SqlCommand(sql, connection);
        AddQueryParameters(command, userId, query);
        command.Parameters.Add(new SqlParameter("@FirstRow", SqlDbType.BigInt) { Value = (long)(query.Page - 1) * query.PageSize + 1 });
        command.Parameters.Add(new SqlParameter("@LastRow", SqlDbType.BigInt) { Value = (long)query.Page * query.PageSize });

        var items = new List<RegistrationMediaRecord>();
        var totalCount = 0;
        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        while (await reader.ReadAsync(cancellationToken))
        {
            totalCount = reader.GetInt32(0);
            items.Add(ReadRecord(reader, 1));
        }

        return new RegistrationPage(items, totalCount);
    }

    public async Task<IReadOnlyList<RegistrationMediaRecord>> GetByNumberAsync(
        int userId,
        string number,
        CancellationToken cancellationToken = default)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        const string sql = """
            SELECT r.[Number], m.[Id], m.[UserId], m.[MediaUrl], m.[FileName],
                   g.[latitude], g.[longitude], m.[RecordedAt], m.[UploadedAt], m.[Comment], rt.[Rating],
                   COALESCE(a.[Status], 'NOT_REQUESTED')
            FROM [Registration] r
            INNER JOIN [Rating] rt ON rt.[RegistrationId] = r.[Id]
            INNER JOIN [Media] m ON m.[Id] = rt.[MediaId]
            LEFT JOIN [Geography] g ON g.[Id] = m.[LocationId]
            LEFT JOIN [MediaAnalysisJobs] a ON a.[MediaId] = m.[Id]
            WHERE r.[Number] = @Number AND m.[UserId] = @UserId AND m.[Status] <> 'DELETED'
            ORDER BY m.[RecordedAt] DESC, m.[Id] DESC;
            """;

        await using var command = new SqlCommand(sql, connection);
        command.Parameters.Add(new SqlParameter("@Number", SqlDbType.NVarChar, 16) { Value = number });
        command.Parameters.Add(new SqlParameter("@UserId", SqlDbType.Int) { Value = userId });

        var items = new List<RegistrationMediaRecord>();
        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        while (await reader.ReadAsync(cancellationToken))
        {
            items.Add(ReadRecord(reader, 0));
        }

        return items;
    }

    private static void AddQueryParameters(SqlCommand command, int userId, RegistrationQuery query)
    {
        command.Parameters.Add(new SqlParameter("@UserId", SqlDbType.Int) { Value = userId });
        command.Parameters.Add(new SqlParameter("@SearchNumber", SqlDbType.NVarChar, 16) { Value = (object?)query.SearchNumber ?? DBNull.Value });
        command.Parameters.Add(new SqlParameter("@Latitude", SqlDbType.Float) { Value = (object?)query.Latitude ?? DBNull.Value });
        command.Parameters.Add(new SqlParameter("@Longitude", SqlDbType.Float) { Value = (object?)query.Longitude ?? DBNull.Value });
        command.Parameters.Add(new SqlParameter("@RadiusKm", SqlDbType.Float) { Value = query.RadiusKm });
        command.Parameters.Add(new SqlParameter("@RecordedFrom", SqlDbType.DateTime2) { Value = (object?)query.RecordedFrom?.UtcDateTime ?? DBNull.Value });
        command.Parameters.Add(new SqlParameter("@RecordedTo", SqlDbType.DateTime2) { Value = (object?)query.RecordedTo?.UtcDateTime ?? DBNull.Value });
        command.Parameters.Add(new SqlParameter("@Rating", SqlDbType.Int) { Value = (object?)query.Rating ?? DBNull.Value });
    }

    private static string SortDirection(bool descending) => descending ? "DESC" : "ASC";

    private static RegistrationMediaRecord ReadRecord(SqlDataReader reader, int offset)
    {
        return new RegistrationMediaRecord(
            RegistrationNumber: reader.GetString(offset),
            MediaId: reader.GetInt32(offset + 1),
            UserId: reader.GetInt32(offset + 2),
            MediaUrl: reader.IsDBNull(offset + 3) ? null : reader.GetString(offset + 3),
            FileName: reader.GetString(offset + 4),
            Latitude: reader.IsDBNull(offset + 5) ? null : reader.GetDecimal(offset + 5),
            Longitude: reader.IsDBNull(offset + 6) ? null : reader.GetDecimal(offset + 6),
            RecordedAt: reader.IsDBNull(offset + 7) ? null : new DateTimeOffset(reader.GetDateTime(offset + 7), TimeSpan.Zero),
            UploadedAt: new DateTimeOffset(reader.GetDateTime(offset + 8), TimeSpan.Zero),
            Comment: reader.IsDBNull(offset + 9) ? null : reader.GetString(offset + 9),
            Rating: reader.IsDBNull(offset + 10) ? null : reader.GetInt32(offset + 10),
            AnalysisStatus: reader.GetString(offset + 11));
    }
}
