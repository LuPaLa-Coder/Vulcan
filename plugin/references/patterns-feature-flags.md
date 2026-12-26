# Feature flags — Microsoft.FeatureManagement

## Setup e Utilizzo

```csharp
// Program.cs
builder.Services.AddFeatureManagement();

// Isolamento dietro interfaccia (mai if(feature) sparso)
public sealed class OrderService(
    IFeatureManager features,
    IOrderRepository legacy,
    IOrderRepositoryV2 modern) : IOrderService
{
    public async Task<IReadOnlyList<OrderDto>> GetAllAsync(CancellationToken ct)
        => await features.IsEnabledAsync("ModernOrderQuery")
            ? modern.GetAllAsync(ct)
            : legacy.GetAllAsync(ct);
}
```

## Anti-pattern Feature Flags

| # | Pattern | Fix |
|---|---|---|
| FF1 | Flag permanente mai rimosso | Ogni flag ha data di rimozione (es. `// TODO: rimuovere entro 2026-09`) |
| FF2 | `if (featureManager.IsEnabledAsync(...))` in 50 punti | Isolare dietro interfaccia, una sola factory |
| FF3 | Flag per ogni piccola variazione | Solo per cambiamenti con rischio rollback |
