# Performance profiling

## BenchmarkDotNet Template

Richiede **BenchmarkDotNet 0.14+** per il moniker `RuntimeMoniker.Net100` (.NET 10). Se il progetto usa una versione precedente, verificare il moniker più recente supportato in quella versione prima di usare questo template.

```csharp
[SimpleJob(RuntimeMoniker.Net100)]
[MemoryDiagnoser]
[MarkdownExporter]
public sealed class OrderServiceBenchmarks
{
    private IOrderService _service = null!;

    [GlobalSetup]
    public void Setup() => _service = new OrderService(
        new FakeRepository(1000), TimeProvider.System);

    [Benchmark(Baseline = true)]
    public async Task<List<OrderDto>> Baseline()
        => await _service.GetAllAsync(CancellationToken.None);

    [Benchmark]
    public async Task<List<OrderDto>> Optimized()
        => await _service.GetAllOptimizedAsync(CancellationToken.None);
}
```

## Anti-pattern Profiling

| # | Pattern | Fix |
|---|---|---|
| PROF1 | Ottimizzare senza misurare | `dotnet-counters` prima, BenchmarkDotNet dopo |
| PROF2 | Benchmark senza `[MemoryDiagnoser]` | GC pressure domina la CPU |
| PROF3 | Single-shot timing con `Stopwatch` | Usa BenchmarkDotNet (warmup, statistiche, tiered JIT) |
