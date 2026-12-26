# API HTTP e contratti

## Minimal API vs Controller

- **Minimal API** (default per API semplici/medie, microservizi, serverless, team piccoli).
- **Controller** quando servono filter/action filter avanzati, convenzioni MVC, API complesse con team grandi.
- Entrambi: DI, validation, authorization, OpenAPI.

```csharp
var builder = WebApplication.CreateBuilder(args);
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();
builder.Services.AddHealthChecks();
var app = builder.Build();

var itemsGroup = app.MapGroup("/api/items")
    .WithTags("Items").WithOpenApi().RequireAuthorization();

itemsGroup.MapGet("/", async (IItemService service, int? top, int? skip, CancellationToken ct) =>
    Results.Ok(await service.GetAllAsync(top ?? 20, skip ?? 0, ct)))
    .WithName("GetItems");

itemsGroup.MapGet("/{id:guid}", async (Guid id, IItemService service, CancellationToken ct) =>
    await service.GetByIdAsync(id, ct) is { } item ? Results.Ok(item) : Results.NotFound())
    .WithName("GetItemById");

itemsGroup.MapPost("/", async (CreateItemDto dto, IItemService service, IValidator<CreateItemDto> validator, CancellationToken ct) =>
{
    var validation = await validator.ValidateAsync(dto, ct);
    if (!validation.IsValid) return Results.ValidationProblem(validation.ToDictionary());
    var created = await service.CreateAsync(dto, ct);
    return Results.Created($"/api/items/{created.Id}", created);
}).WithName("CreateItem");

app.Run();
```

## Result Pattern (OneOf) vs eccezioni

`OneOf<T, TError>` per errori di dominio **prevedibili** (not found, validazione fallita). Riserva le eccezioni a errori infrastrutturali e bug. Per dominio semplice senza esiti alternativi espliciti, ritorno diretto + eccezione va bene.

```csharp
public Task<OneOf<Order, NotFound, ValidationFailed>> CreateOrderAsync(CreateOrderDto dto, CancellationToken ct = default);

var result = await orderService.CreateOrderAsync(dto);
result.Switch(
    order => Results.Created($"/orders/{order.Id}", order),
    notFound => Results.NotFound(notFound.Message),
    invalid => Results.UnprocessableEntity(invalid.Errors));
```

## Streaming — IAsyncEnumerable

Usa `IAsyncEnumerable<T>` per dataset grandi/paginazione lazy; per liste piccole già in memoria, ritorna la collection.

```csharp
public async IAsyncEnumerable<ItemDto> StreamItemsAsync([EnumeratorCancellation] CancellationToken ct = default)
{
    await foreach (var batch in _repository.GetBatchesAsync(ct))
        foreach (var item in batch)
            yield return _mapper.Map<ItemDto>(item);
}
```

## gRPC vs REST

- **gRPC**: service-to-service, streaming bidirezionale, alta performance, contratti rigorosi (.proto).
- **REST**: API pubbliche, browser client, tooling HTTP standard.

```csharp
builder.Services.AddGrpc();
app.MapGrpcService<OrderGrpcService>();

public sealed class OrderGrpcService : Orders.OrdersBase
{
    public override async Task<OrderResponse> GetOrder(OrderRequest request, ServerCallContext context) { /* ... */ }
}
```

## API Versioning

Applica versioning esplicito quando l'API è pubblica, consumer esterni, o breaking change sono inevitabili. Salta per API interne monolitiche a consumer unico.

| Strategy | Struttura | QUANDO |
|---|---|---|
| **URL path** | `/api/v1/orders`, `/api/v2/orders` | più leggibile, routing esplicito. **Default** |
| **Query string** | `/api/orders?api-version=1` | URL pulito, facile da cambiare lato client |
| **Header** | `X-API-Version: 1` | URL invariato, versioning a livello di trasporto |
| **Content negotiation** | `Accept: application/vnd.myapp.v1+json` | massima flessibilità, più complesso |

```csharp
// URL path versioning con MapGroup
var v1 = app.MapGroup("/api/v1/items");
v1.MapGet("/", ...);

var v2 = app.MapGroup("/api/v2/items");
v2.MapGet("/", ...);
```

Usa `Asp.Versioning.Http` per versioning dichiarativo con Controller/Minimal API. **Non** versionare se l'API ha un solo consumer e breaking change sono gestiti con deploy coordinati.

## OpenAPI / Swagger

- `Microsoft.AspNetCore.OpenApi` + `Scalar.AspNetCore` o `Swashbuckle` per documentazione interattiva.
- Default: `AddOpenApi()` con descrizioni esplicite su gruppo/endpoint:

```csharp
itemsGroup.MapGet("/", ...)
    .WithName("GetItems")
    .WithDescription("Restituisce la lista paginata di items")
    .WithOpenApi();
```

- Per API pubbliche: genera file OpenAPI spec in CI e pubblicalo (es. SwaggerHub, Stoplight).
- Usa `[ExcludeFromDescription]` per endpoint interni/sanità.
