# Distributed caching

## Pattern: Cache-Aside con Stampede Protection

```csharp
public sealed class CacheAside<T>(
    IDistributedCache cache,
    Func<string, CancellationToken, Task<T>> factory,
    int ttlSeconds = 300,
    TimeSpan? populateTimeout = null)
{
    private readonly ConcurrentDictionary<string, Lazy<Task<T>>> _inflight = [];

    public async ValueTask<T> GetAsync(string key, CancellationToken ct = default)
    {
        var cached = await cache.GetAsync(key, ct);
        if (cached is not null) return JsonSerializer.Deserialize<T>(cached)!;

        var operation = _inflight.GetOrAdd(
            key,
            cacheKey => new Lazy<Task<T>>(
                () => PopulateAndRemoveAsync(cacheKey),
                LazyThreadSafetyMode.ExecutionAndPublication));

        var population = operation.Value;
        _ = population.ContinueWith(
            static task => _ = task.Exception,
            CancellationToken.None,
            TaskContinuationOptions.OnlyOnFaulted | TaskContinuationOptions.ExecuteSynchronously,
            TaskScheduler.Default);
        return await population.WaitAsync(ct);
    }

    private async Task<T> PopulateAndRemoveAsync(string key)
    {
        using var timeout = new CancellationTokenSource(
            populateTimeout ?? TimeSpan.FromSeconds(30));
        try
        {
            var cached = await cache.GetAsync(key, timeout.Token);
            if (cached is not null) return JsonSerializer.Deserialize<T>(cached)!;

            var value = await factory(key, timeout.Token);
            await cache.SetAsync(
                key,
                JsonSerializer.SerializeToUtf8Bytes(value),
                new DistributedCacheEntryOptions
                {
                    AbsoluteExpirationRelativeToNow = TimeSpan.FromSeconds(ttlSeconds)
                },
                timeout.Token);
            return value;
        }
        finally
        {
            _inflight.TryRemove(key, out _);
        }
    }
}
```

Registra `CacheAside<T>` come singleton, oppure sposta `_inflight` in un
coordinatore singleton condiviso: un'istanza transient non protegge richieste
concorrenti. Il token del singolo caller interrompe solo `WaitAsync(ct)`; il
popolamento condiviso usa un timeout proprio e rimuove sempre la chiave.

```csharp
builder.Services.AddSingleton<CacheAside<OrderDto>>(sp =>
{
    var scopes = sp.GetRequiredService<IServiceScopeFactory>();
    return new CacheAside<OrderDto>(
        sp.GetRequiredService<IDistributedCache>(),
        async (key, ct) =>
        {
            await using var scope = scopes.CreateAsyncScope();
            return await scope.ServiceProvider
                .GetRequiredService<IOrderRepository>()
                .GetByCacheKeyAsync(key, ct);
        });
});
```

La factory singleton non deve catturare servizi scoped: crea uno scope per ogni
popolamento, come nell'esempio.

## Cache Invalidation

| Strategia | Consistenza | Costo | Quando |
|---|---|---|---|
| **TTL semplice** | Eventuale | Zero | Dati tolleranti stale |
| **Write-through** | Forte | Latenza scrittura | Coerenza richiesta |
| **Write-behind** | Eventuale | Complessità | Alte write |
| **Tag-based bulk** | Eventuale | Media | Dati correlati (`user-{id}-*`) |
