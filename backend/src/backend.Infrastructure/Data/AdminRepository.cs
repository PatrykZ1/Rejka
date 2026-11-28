using System.Data;
using backend.Application.Interfaces.Admin;
using backend.Domain.Media;
using backend.Domain.Users;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Options;
using MediaFile = backend.Domain.Media.File;

namespace backend.Infrastructure.Data;

public sealed class AdminRepository(IOptions<DatabaseOptions> options) : IAdminRepository
{
    private readonly DatabaseOptions _options = options.Value;

    public async Task<AdminUserPage> SearchUsersAsync(
        AdminUserQuery query,
        CancellationToken cancellationToken = default)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        var whereSql = """
            (@SearchUsername IS NULL OR u.[Username] LIKE N'%' + @SearchUsername + N'%')
            AND (@Email IS NULL OR u.[Email] LIKE N'%' + @Email + N'%')
            AND (@State IS NULL OR u.[Status] = @State)
            AND (@CreatedFrom IS NULL OR u.[CreatedAt] >= @CreatedFrom)
            AND (@CreatedTo IS NULL OR u.[CreatedAt] <= @CreatedTo)
            """;

        await using var countCommand = new SqlCommand(
            $"SELECT COUNT(*) FROM [User] u WHERE {whereSql};",
            connection);
        AddUserSearchParameters(countCommand, query);
        var totalCount = Convert.ToInt32(await countCommand.ExecuteScalarAsync(cancellationToken));

        var orderColumn = query.Sorting switch
        {
            "EMAIL" => "u.[Email]",
            "CREATED_AT" => "u.[CreatedAt]",
            "DELETED_AT" => "u.[DeletedAt]",
            _ => "u.[Username]"
        };
        var direction = query.SortingDescending ? "DESC" : "ASC";
        await using var command = new SqlCommand($"""
            SELECT u.[Id], u.[Username], u.[Email], u.[Status], u.[CreatedAt], u.[DeletedAt]
            FROM [User] u
            WHERE {whereSql}
            ORDER BY {orderColumn} {direction}, u.[Id] {direction}
            OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY;
            """, connection);
        AddUserSearchParameters(command, query);
        command.Parameters.Add(new SqlParameter("@Offset", SqlDbType.BigInt)
        {
            Value = (long)(query.Page - 1) * query.PageSize
        });
        command.Parameters.Add(new SqlParameter("@PageSize", SqlDbType.Int) { Value = query.PageSize });

        var users = new List<AdminUserRecord>();
        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        while (await reader.ReadAsync(cancellationToken))
        {
            users.Add(ReadUser(reader));
        }

        return new AdminUserPage(users, totalCount);
    }

    public async Task<AdminUserRecord?> GetUserByIdAsync(
        int userId,
        CancellationToken cancellationToken = default)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        const string sql = """
            SELECT [Id], [Username], [Email], [Status], [CreatedAt], [DeletedAt]
            FROM [User]
            WHERE [Id] = @UserId;
            """;
        await using var command = new SqlCommand(sql, connection);
        command.Parameters.Add(new SqlParameter("@UserId", SqlDbType.Int) { Value = userId });

        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        return await reader.ReadAsync(cancellationToken) ? ReadUser(reader) : null;
    }

    public async Task<UpdateUserStateResult> UpdateUserStateAsync(
        int userId,
        UserState newState,
        DateTimeOffset changedAt,
        CancellationToken cancellationToken = default)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);
        await using var transaction = (SqlTransaction)await connection.BeginTransactionAsync(cancellationToken);

        const string selectSql = """
            SELECT [Id], [Username], [Email], [PasswordHash], [Status], [CreatedAt], [DeletedAt]
            FROM [User] WITH (UPDLOCK, ROWLOCK)
            WHERE [Id] = @UserId;
            """;
        await using var selectCommand = new SqlCommand(selectSql, connection, transaction);
        selectCommand.Parameters.Add(new SqlParameter("@UserId", SqlDbType.Int) { Value = userId });

        User? user = null;
        await using (var reader = await selectCommand.ExecuteReaderAsync(cancellationToken))
        {
            if (await reader.ReadAsync(cancellationToken))
            {
                var statusText = reader.GetString(4);
                if (!Enum.TryParse<UserState>(statusText, true, out var state))
                {
                    throw new InvalidOperationException($"Unknown user state '{statusText}'.");
                }

                user = new User(
                    reader.GetInt32(0),
                    reader.GetString(1),
                    reader.GetString(2),
                    reader.GetString(2).ToUpperInvariant(),
                    reader.GetString(3),
                    state,
                    new DateTimeOffset(reader.GetDateTime(5), TimeSpan.Zero),
                    reader.IsDBNull(6) ? null : new DateTimeOffset(reader.GetDateTime(6), TimeSpan.Zero));
            }
        }

        if (user is null)
        {
            await transaction.RollbackAsync(cancellationToken);
            return UpdateUserStateResult.UserNotFound;
        }

        if (!user.ChangeState(newState, changedAt))
        {
            await transaction.RollbackAsync(cancellationToken);
            return UpdateUserStateResult.InvalidTransition;
        }

        const string updateSql = """
            UPDATE [User]
            SET [Status] = @Status, [DeletedAt] = @DeletedAt
            WHERE [Id] = @UserId;
            """;
        await using var updateCommand = new SqlCommand(updateSql, connection, transaction);
        updateCommand.Parameters.Add(new SqlParameter("@Status", SqlDbType.NVarChar, 32)
        {
            Value = user.State.ToString().ToUpperInvariant()
        });
        updateCommand.Parameters.Add(new SqlParameter("@DeletedAt", SqlDbType.DateTime2)
        {
            Value = (object?)user.DeletedAt?.UtcDateTime ?? DBNull.Value
        });
        updateCommand.Parameters.Add(new SqlParameter("@UserId", SqlDbType.Int) { Value = userId });
        await updateCommand.ExecuteNonQueryAsync(cancellationToken);

        await transaction.CommitAsync(cancellationToken);
        return UpdateUserStateResult.Updated;
    }

    public async Task<AdminMediaPage> SearchMediaAsync(
        AdminMediaQuery query,
        CancellationToken cancellationToken = default)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        const string whereSql = """
            m.[Status] <> 'DELETED'
            AND (@SearchTitle IS NULL OR m.[FileName] LIKE N'%' + @SearchTitle + N'%')
            AND (@SearchUsername IS NULL OR u.[Username] LIKE N'%' + @SearchUsername + N'%')
            AND (@RecordedFrom IS NULL OR m.[RecordedAt] >= @RecordedFrom)
            AND (@RecordedTo IS NULL OR m.[RecordedAt] <= @RecordedTo)
            AND
            (
                @Latitude IS NULL OR
                6371.0 * 2 * ASIN(SQRT(
                    POWER(SIN(RADIANS(CAST(g.[latitude] AS FLOAT) - @Latitude) / 2), 2) +
                    COS(RADIANS(@Latitude)) * COS(RADIANS(CAST(g.[latitude] AS FLOAT))) *
                    POWER(SIN(RADIANS(CAST(g.[longitude] AS FLOAT) - @Longitude) / 2), 2)
                )) <= @RadiusKm
            )
            """;
        var direction = query.SortingDescending ? "DESC" : "ASC";
        var orderColumn = query.Sorting switch
        {
            "RECORDED_AT" => "m.[RecordedAt]",
            "RATING" => "(SELECT AVG(CAST(r.[Rating] AS FLOAT)) FROM [Rating] r WHERE r.[MediaId] = m.[Id])",
            _ => "m.[FileName]"
        };

        await using var countCommand = new SqlCommand($"""
            SELECT COUNT(*)
            FROM [Media] m
            INNER JOIN [User] u ON u.[Id] = m.[UserId]
            LEFT JOIN [Geography] g ON g.[Id] = m.[LocationId]
            WHERE {whereSql};
            """, connection);
        AddMediaSearchParameters(countCommand, query);
        var totalCount = Convert.ToInt32(await countCommand.ExecuteScalarAsync(cancellationToken));

        await using var command = new SqlCommand($"""
            SELECT m.[Id], m.[UserId], m.[LocationId], m.[RecordedAt], m.[UploadedAt], m.[Comment], m.[Status], m.[MediaUrl], m.[FileName],
                   g.[latitude], g.[longitude], COALESCE(a.[Status], 'NOT_REQUESTED')
            FROM [Media] m
            INNER JOIN [User] u ON u.[Id] = m.[UserId]
            LEFT JOIN [Geography] g ON g.[Id] = m.[LocationId]
            LEFT JOIN [MediaAnalysisJobs] a ON a.[MediaId] = m.[Id]
            WHERE {whereSql}
            ORDER BY {orderColumn} {direction}, m.[UploadedAt] DESC, m.[Id] DESC
            OFFSET @Offset ROWS FETCH NEXT @PageSize ROWS ONLY;
            """, connection);
        AddMediaSearchParameters(command, query);
        command.Parameters.Add(new SqlParameter("@Offset", SqlDbType.BigInt)
        {
            Value = (long)(query.Page - 1) * query.PageSize
        });
        command.Parameters.Add(new SqlParameter("@PageSize", SqlDbType.Int) { Value = query.PageSize });

        var items = new List<MediaFile>();
        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        while (await reader.ReadAsync(cancellationToken))
        {
            items.Add(MediaRepository.ReadMedia(reader));
        }

        return new AdminMediaPage(items, totalCount);
    }

    public async Task<IReadOnlyDictionary<int, IReadOnlyList<AdminMediaRating>>> GetMediaRatingsAsync(
        IReadOnlyCollection<int> mediaIds,
        CancellationToken cancellationToken = default)
    {
        var ids = mediaIds.Distinct().ToArray();
        if (ids.Length == 0)
        {
            return new Dictionary<int, IReadOnlyList<AdminMediaRating>>();
        }

        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        var parameterNames = ids.Select((_, index) => $"@MediaId{index}").ToArray();
        var sql = $"""
            SELECT r.[MediaId], reg.[Number], r.[Rating]
            FROM [Rating] r
            INNER JOIN [Registration] reg ON reg.[Id] = r.[RegistrationId]
            WHERE r.[MediaId] IN ({string.Join(", ", parameterNames)})
            ORDER BY r.[MediaId], reg.[Number];
            """;
        await using var command = new SqlCommand(sql, connection);
        for (var index = 0; index < ids.Length; index++)
        {
            command.Parameters.Add(new SqlParameter(parameterNames[index], SqlDbType.Int) { Value = ids[index] });
        }

        var ratings = new Dictionary<int, List<AdminMediaRating>>();
        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        while (await reader.ReadAsync(cancellationToken))
        {
            var mediaId = reader.GetInt32(0);
            if (!ratings.TryGetValue(mediaId, out var values))
            {
                values = [];
                ratings.Add(mediaId, values);
            }

            values.Add(new AdminMediaRating(
                reader.GetString(1),
                reader.IsDBNull(2) ? null : reader.GetInt32(2)));
        }

        return ratings.ToDictionary(
            pair => pair.Key,
            pair => (IReadOnlyList<AdminMediaRating>)pair.Value);
    }

    public async Task<AdminSystemStats> GetSystemStatsAsync(CancellationToken cancellationToken = default)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        const string sql = """
            SELECT
                (SELECT COUNT(*) FROM [User]) AS [TotalUsers],
                (SELECT COUNT(*) FROM [User] WHERE [Status] = 'ACTIVE') AS [ActiveUsers],
                (SELECT COUNT(*) FROM [User] WHERE [Status] = 'ADMIN') AS [AdminUsers],
                (SELECT COUNT(*) FROM [User] WHERE [Status] = 'BLOCKED') AS [BlockedUsers],
                (SELECT COUNT(*) FROM [User] WHERE [Status] = 'DELETED') AS [DeletedUsers],
                (SELECT COUNT(*) FROM [Media] WHERE [Status] <> 'DELETED') AS [TotalMedia],
                (SELECT COUNT(*) FROM [Media] WHERE [Status] = 'DELETED') AS [DeletedMedia],
                (SELECT COUNT(*) FROM [Media] m LEFT JOIN [MediaAnalysisJobs] a ON a.[MediaId] = m.[Id]
                 WHERE m.[Status] <> 'DELETED' AND COALESCE(a.[Status], 'NOT_REQUESTED') = 'NOT_REQUESTED') AS [NotRequestedMedia],
                (SELECT COUNT(*) FROM [Media] m INNER JOIN [MediaAnalysisJobs] a ON a.[MediaId] = m.[Id]
                 WHERE m.[Status] <> 'DELETED' AND a.[Status] = 'PENDING') AS [PendingMedia],
                (SELECT COUNT(*) FROM [Media] m INNER JOIN [MediaAnalysisJobs] a ON a.[MediaId] = m.[Id]
                 WHERE m.[Status] <> 'DELETED' AND a.[Status] = 'PROCESSING') AS [ProcessingMedia],
                (SELECT COUNT(*) FROM [Media] m INNER JOIN [MediaAnalysisJobs] a ON a.[MediaId] = m.[Id]
                 WHERE m.[Status] <> 'DELETED' AND a.[Status] = 'COMPLETED') AS [CompletedMedia],
                (SELECT COUNT(*) FROM [Media] m INNER JOIN [MediaAnalysisJobs] a ON a.[MediaId] = m.[Id]
                 WHERE m.[Status] <> 'DELETED' AND a.[Status] = 'FAILED') AS [FailedMedia],
                (SELECT COUNT(*) FROM [Registration]) AS [TotalRegistrations],
                (SELECT COUNT(*) FROM [Rating] WHERE [Rating] IS NOT NULL) AS [TotalRatings];
            """;
        await using var command = new SqlCommand(sql, connection);
        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        if (!await reader.ReadAsync(cancellationToken))
        {
            throw new InvalidOperationException("Failed to retrieve system statistics.");
        }

        return new AdminSystemStats(
            reader.GetInt32(0),
            reader.GetInt32(1),
            reader.GetInt32(2),
            reader.GetInt32(3),
            reader.GetInt32(4),
            reader.GetInt32(5),
            reader.GetInt32(6),
            reader.GetInt32(7),
            reader.GetInt32(8),
            reader.GetInt32(9),
            reader.GetInt32(10),
            reader.GetInt32(11),
            reader.GetInt32(12),
            reader.GetInt32(13));
    }

    private static AdminUserRecord ReadUser(SqlDataReader reader)
    {
        var stateText = reader.GetString(3);
        if (!Enum.TryParse<UserState>(stateText, true, out var state))
        {
            throw new InvalidOperationException($"Unknown user state '{stateText}'.");
        }

        return new AdminUserRecord(
            reader.GetInt32(0),
            reader.GetString(1),
            reader.GetString(2),
            state,
            new DateTimeOffset(reader.GetDateTime(4), TimeSpan.Zero),
            reader.IsDBNull(5) ? null : new DateTimeOffset(reader.GetDateTime(5), TimeSpan.Zero));
    }

    private static void AddUserSearchParameters(SqlCommand command, AdminUserQuery query)
    {
        command.Parameters.Add(new SqlParameter("@SearchUsername", SqlDbType.NVarChar, 64)
        {
            Value = (object?)query.SearchUsername ?? DBNull.Value
        });
        command.Parameters.Add(new SqlParameter("@Email", SqlDbType.NVarChar, 255)
        {
            Value = (object?)query.Email ?? DBNull.Value
        });
        command.Parameters.Add(new SqlParameter("@State", SqlDbType.NVarChar, 32)
        {
            Value = query.State is null ? DBNull.Value : query.State.Value.ToString().ToUpperInvariant()
        });
        command.Parameters.Add(new SqlParameter("@CreatedFrom", SqlDbType.DateTime2)
        {
            Value = (object?)query.CreatedFrom?.UtcDateTime ?? DBNull.Value
        });
        command.Parameters.Add(new SqlParameter("@CreatedTo", SqlDbType.DateTime2)
        {
            Value = (object?)query.CreatedTo?.UtcDateTime ?? DBNull.Value
        });
    }

    private static void AddMediaSearchParameters(SqlCommand command, AdminMediaQuery query)
    {
        command.Parameters.Add(new SqlParameter("@SearchTitle", SqlDbType.NVarChar, 255)
        {
            Value = (object?)query.SearchTitle ?? DBNull.Value
        });
        command.Parameters.Add(new SqlParameter("@SearchUsername", SqlDbType.NVarChar, 64)
        {
            Value = (object?)query.SearchUsername ?? DBNull.Value
        });
        command.Parameters.Add(new SqlParameter("@Latitude", SqlDbType.Float)
        {
            Value = (object?)query.Latitude ?? DBNull.Value
        });
        command.Parameters.Add(new SqlParameter("@Longitude", SqlDbType.Float)
        {
            Value = (object?)query.Longitude ?? DBNull.Value
        });
        command.Parameters.Add(new SqlParameter("@RadiusKm", SqlDbType.Float) { Value = query.RadiusKm });
        command.Parameters.Add(new SqlParameter("@RecordedFrom", SqlDbType.DateTime2)
        {
            Value = (object?)query.RecordedFrom?.UtcDateTime ?? DBNull.Value
        });
        command.Parameters.Add(new SqlParameter("@RecordedTo", SqlDbType.DateTime2)
        {
            Value = (object?)query.RecordedTo?.UtcDateTime ?? DBNull.Value
        });
    }
}
