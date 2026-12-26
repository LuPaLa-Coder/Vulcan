# CQRS

## CQRS Base (stesso DB) — Default

```csharp
// Command — muta lo stato, restituisce esito tipizzato
public sealed record CreateOrderCommand(
    Guid CustomerId,
    List<OrderLineDto> Lines
) : IRequest<OneOf<OrderCreated, ValidationFailed>>;

public sealed class CreateOrderHandler(IAppDbContext db, TimeProvider clock)
    : IRequestHandler<CreateOrderCommand, OneOf<OrderCreated, ValidationFailed>>
{
    public async Task<OneOf<OrderCreated, ValidationFailed>> Handle(
        CreateOrderCommand cmd, CancellationToken ct)
    {
        var orderResult = Order.Create(cmd.CustomerId, cmd.Lines, clock.GetUtcNow());
        if (orderResult.IsT1) return (ValidationFailed)orderResult.AsT1;

        var order = orderResult.AsT0;
        db.Orders.Add(order);
        await db.SaveChangesAsync(ct);
        return new OrderCreated(order.Id, order.Total);
    }
}

// Query — lettura senza side effect, AsNoTracking obbligatorio
public sealed record GetOrderQuery(Guid OrderId)
    : IRequest<OneOf<OrderDto, NotFound>>;

public sealed class GetOrderHandler(IAppDbContext db)
    : IRequestHandler<GetOrderQuery, OneOf<OrderDto, NotFound>>
{
    public async Task<OneOf<OrderDto, NotFound>> Handle(
        GetOrderQuery q, CancellationToken ct)
    {
        var order = await db.Orders
            .AsNoTracking()
            .Where(o => o.Id == q.OrderId)
            .Select(o => new OrderDto(o.Id, o.CustomerId, o.Total, o.Status))
            .FirstOrDefaultAsync(ct);
        return order is not null ? order : new NotFound($"Order {q.OrderId}");
    }
}
```

## CQRS con Read Store Separato

Attiva quando il read model diverge significativamente:
- **Write side**: EF Core + PostgreSQL (integrità transazionale, domain events, audit)
- **Read side**: Dapper + SQL Server read replica (query denormalizzate, performance)
- **Sync**: Outbox Pattern — dopo commit write, background worker pubblica eventi di dominio; proiettore aggiorna read store in modo asincrono (eventual consistency)

## CQRS + MediatR — Quando sì / quando no

| Usa MediatR | Non usare MediatR |
|---|---|
| Pipeline behavior cross-cutting (validation, logging, transaction) su molti handler | < 10 handler totali |
| Comandi/queries multipli per feature | Feature a singola operazione CRUD |
| Disaccoppiamento controller→handler necessario | Progetto piccolo, team unico |

## Anti-pattern CQRS

| # | Pattern | Fix |
|---|---|---|
| CQRS1 | Command che restituisce entity invece di result type | `OneOf<T, TError>` o result dedicato |
| CQRS2 | Query con SaveChanges | Query = read-only, mai side effect |
| CQRS3 | Stesso DTO per Command e Query | Command input ≠ Query output — responsabilità diverse |
| CQRS4 | CQRS + Event Sourcing per CRUD semplice | Overengineering enorme; rimuovere Event Sourcing |
| CQRS5 | Read store aggiornato in modo sincrono nella stessa transazione | Outbox + eventual consistency |
