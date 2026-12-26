# GraphQL — HotChocolate

## Setup

Verificare il nome esatto del metodo (`AddMaxExecutionDepth` o `AddMaxExecutionDepthRule` a seconda della versione) contro la versione di HotChocolate in uso.

```csharp
// Program.cs
builder.Services
    .AddGraphQLServer()
    .AddQueryType<OrderQueries>()
    .AddMutationType<OrderMutations>()
    .AddSubscriptionType<OrderSubscriptions>()
    .AddFiltering()
    .AddSorting()
    .AddProjections()
    .AddMaxExecutionDepth(10)
    .AddDiagnosticEventListener<GraphQlErrorLogger>();

app.MapGraphQL();
```

## Query + DataLoader (N+1 Prevention)

```csharp
[QueryType]
public sealed class OrderQueries
{
    [UsePaging]
    [UseFiltering]
    [UseSorting]
    public IQueryable<Order> GetOrders([Service] AppDbContext db)
        => db.Orders.AsNoTracking();  // AsNoTracking obbligatorio su query read-only

    public async Task<Order?> GetOrderById(
        [Service] AppDbContext db, Guid id, CancellationToken ct)
        => await db.Orders.AsNoTracking().FirstOrDefaultAsync(o => o.Id == id, ct);
}

// DataLoader per batch N+1
public sealed class CustomerByIdDataLoader(
    IBatchScheduler scheduler,
    AppDbContext db) : BatchDataLoader<Guid, Customer>(scheduler)
{
    protected override async Task<IReadOnlyDictionary<Guid, Customer>> LoadBatchAsync(
        IReadOnlyList<Guid> keys, CancellationToken ct)
    {
        return await db.Customers
            .Where(c => keys.Contains(c.Id))
            .ToDictionaryAsync(c => c.Id, ct);
    }
}
```

## Mutation con Result Pattern

```csharp
[MutationType]
public sealed class OrderMutations
{
    [Error<ValidationFailed>]
    public async Task<Order> CreateOrder(
        [Service] IMediator mediator,
        CreateOrderInput input,
        CancellationToken ct)
    {
        var result = await mediator.Send(
            new CreateOrderCommand(input.CustomerId, input.Lines), ct);
        return result.Match(
            order => order,
            failed => throw new GraphQLException(
                ErrorBuilder.New().SetMessage(failed.Message).SetCode("VALIDATION").Build()));
    }
}
```

## Subscription (Real-Time)

```csharp
[SubscriptionType]
public sealed class OrderSubscriptions
{
    [Subscribe]
    [Topic("orders/{orderId}")]
    public OrderStatusChanged OrderStatusChanged(
        [EventMessage] OrderStatusChanged status, Guid orderId) => status;

    // Pubblicazione da servizio
    // await eventSender.SendAsync($"orders/{orderId}", status, ct);
}
```

## Anti-pattern GraphQL

| # | Pattern | Fix |
|---|---|---|
| GQL1 | `[UseProjections]` senza DataLoader | N+1 devastante: DataLoader obbligatorio |
| GQL2 | Query senza depth/complexity limit | `AddMaxExecutionDepth(10)` + cost analyzer |
| GQL3 | Stessa entity per input e output | Input type dedicato per mutation |
| GQL4 | Subscription senza `[Topic]` | Routing selettivo obbligatorio |
| GQL5 | EF Core tracking su query GraphQL | `AsNoTracking()` sempre su query |
