using System.Data;
using Microsoft.Data.SqlClient;

namespace FitLifeHub.App.Data;

/// <summary>Lớp truy cập dữ liệu chung: đọc bảng, thực thi lệnh, chạy trong transaction.</summary>
public interface ISqlDb
{
    Task<DataTable> QueryAsync(string sql, Action<SqlParameterCollection>? bind = null, bool isProc = false);
    Task<object?> ScalarAsync(string sql, Action<SqlParameterCollection>? bind = null);
    Task<int> ExecuteAsync(string sql, Action<SqlParameterCollection>? bind = null);
    Task<T> InTransactionAsync<T>(Func<SqlConnection, SqlTransaction, Task<T>> work);
}

public class SqlDb : ISqlDb
{
    private readonly string _connectionString;

    public SqlDb(string connectionString) => _connectionString = connectionString;

    private SqlConnection Open()
    {
        var conn = new SqlConnection(_connectionString);
        conn.Open();
        return conn;
    }

    public async Task<DataTable> QueryAsync(string sql, Action<SqlParameterCollection>? bind = null, bool isProc = false)
    {
        await using var conn = Open();
        using var cmd = new SqlCommand(sql, conn);
        if (isProc) cmd.CommandType = CommandType.StoredProcedure;
        bind?.Invoke(cmd.Parameters);
        using var reader = await cmd.ExecuteReaderAsync();
        var table = new DataTable();
        table.Load(reader);
        return table;
    }

    public async Task<object?> ScalarAsync(string sql, Action<SqlParameterCollection>? bind = null)
    {
        await using var conn = Open();
        using var cmd = new SqlCommand(sql, conn);
        bind?.Invoke(cmd.Parameters);
        return await cmd.ExecuteScalarAsync();
    }

    public async Task<int> ExecuteAsync(string sql, Action<SqlParameterCollection>? bind = null)
    {
        await using var conn = Open();
        using var cmd = new SqlCommand(sql, conn);
        bind?.Invoke(cmd.Parameters);
        return await cmd.ExecuteNonQueryAsync();
    }

    public async Task<T> InTransactionAsync<T>(Func<SqlConnection, SqlTransaction, Task<T>> work)
    {
        await using var conn = Open();
        await using var tx = (SqlTransaction)await conn.BeginTransactionAsync();
        try
        {
            var result = await work(conn, tx);
            await tx.CommitAsync();
            return result;
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }
}
