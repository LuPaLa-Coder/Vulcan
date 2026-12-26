# SignalR

## Hub con Interfaccia Tipizzata

```csharp
// Interfaccia lato client — tipo forte, niente magic string
public interface INotificationClient
{
    Task OrderStatusChanged(Guid orderId, string status, DateTimeOffset timestamp);
    Task ItemCreated(ItemDto item);
    Task ErrorOccurred(string code, string message);
}

public sealed class NotificationHub(ILogger<NotificationHub> logger) : Hub<INotificationClient>
{
    public override async Task OnConnectedAsync()
    {
        var userId = Context.UserIdentifier;
        if (!string.IsNullOrEmpty(userId))
            await Groups.AddToGroupAsync(Context.ConnectionId, GroupNames.ForUser(userId));

        logger.LogDebug("Client {ConnectionId} connesso come user {UserId}",
            Context.ConnectionId, userId);
        await base.OnConnectedAsync();
    }

    public override async Task OnDisconnectedAsync(Exception? ex)
    {
        var userId = Context.UserIdentifier;
        if (!string.IsNullOrEmpty(userId))
            await Groups.RemoveFromGroupAsync(Context.ConnectionId, GroupNames.ForUser(userId));

        logger.LogDebug("Client {ConnectionId} disconnesso", Context.ConnectionId);
        await base.OnDisconnectedAsync(ex);
    }
}

// Pubblicazione da servizio (non da Hub)
public sealed class OrderNotifier(
    IHubContext<NotificationHub, INotificationClient> hubContext,
    ILogger<OrderNotifier> logger,
    TimeProvider clock) : IOrderNotifier
{
    public async Task NotifyStatusChange(Guid orderId, string userId, string status, CancellationToken ct)
    {
        await hubContext.Clients
            .User(userId)
            .OrderStatusChanged(orderId, status, clock.GetUtcNow());

        logger.LogInformation("Notifica status ordine {OrderId} → {Status} per user {UserId}", orderId, status, userId);
    }
}

// Registrazione DI richiesta dai componenti che ricevono TimeProvider
builder.Services.AddSingleton(TimeProvider.System);
```

## Streaming Server→Client

```csharp
// Per flussi di dati continui: Channel<T> non blocca il thread dell'Hub
public ChannelReader<ProgressUpdate> StreamProgress(Guid jobId, CancellationToken ct)
{
    var channel = Channel.CreateBounded<ProgressUpdate>(
        new BoundedChannelOptions(100) { FullMode = BoundedChannelFullMode.DropOldest });

    _ = WriteUpdatesAsync(jobId, channel.Writer, ct);
    return channel.Reader;
}

private async Task WriteUpdatesAsync(
    Guid jobId, ChannelWriter<ProgressUpdate> writer, CancellationToken ct)
{
    try
    {
        await foreach (var update in _jobService.GetUpdatesAsync(jobId, ct))
            await writer.WriteAsync(update, ct);
        writer.Complete();
    }
    catch (Exception ex)
    {
        writer.Complete(ex);
    }
}
```

## Scale-Out

| Scenario | Soluzione |
|---|---|
| 2-5 server, < 10k connessioni | **Redis backplane** (`AddStackExchangeRedis()`) |
| > 10k connessioni, serverless | **Azure SignalR Service** o **AWS API Gateway WebSocket** |
| On-premise | Redis backplane |

## Anti-pattern SignalR

| # | Pattern | Fix |
|---|---|---|
| SIG1 | `IHubContext` injection in controller con business logic | Servizio dedicato (vedi `OrderNotifier`) |
| SIG2 | Operazioni I/O dentro Hub (blocca connessione) | `Channel<T>` + background processing |
| SIG3 | Entity con navigation property serializzate in messaggio | DTO dedicati senza cicli |
| SIG4 | Nessun cleanup in `OnDisconnectedAsync` | Rimuovere da Groups, rilasciare risorse |
| SIG5 | String interpolation per group/user ID | Costanti tipizzate o `nameof()` |
