# Servizi: Aspire, observability, Native AOT

## .NET Aspire

Usa Aspire **solo** con più servizi da orchestrare localmente (API + worker + dipendenze). Per servizio singolo è overhead inutile. Fornisce dashboard log/trace/metrics, service discovery, health check + resilience by default.

```csharp
// AppHost/Program.cs
var builder = DistributedApplication.CreateBuilder(args);
var cache = builder.AddRedis("cache");
var db = builder.AddPostgres("postgres").AddDatabase("myappdb");
builder.AddProject<Projects.MyApp_Api>("api").WithReference(cache).WithReference(db);
builder.AddProject<Projects.MyApp_Worker>("worker").WithReference(db);
builder.Build().Run();
```

```csharp
// ServiceDefaults/Extensions.cs
builder.Services.ConfigureHttpClientDefaults(http =>
{
    http.AddStandardResilienceHandler();
    http.AddServiceDiscovery();
});
builder.Services.AddOpenTelemetry()
    .WithTracing(t => t.AddSource("MyApp").AddAspNetCoreInstrumentation())
    .WithMetrics(m => m.AddMeter("MyApp").AddAspNetCoreInstrumentation());
```

**Aspire in produzione**: oltre all'orchestrazione locale, Aspire supporta deployment via `aspire publish` (manifest per Azure Container Apps, Kubernetes, o Docker Compose) e integrazione con Azure Developer CLI (`azd up`). Se il progetto usa già Aspire in sviluppo, preferisci `aspire publish` a una reintroduzione manuale dell'orchestrazione in produzione — è l'estensione naturale dello stesso modello, non un tool separato.

## Observability

Applica per servizi long-running/produzione (vedi Livello 2). Per script/demo basta il logging built-in.

**Logging (Serilog)**: `.ForContext<T>()` nei costruttori; sink `Console` (dev), `OTLP` (prod), `File` (debug); enricher `FromLogContext`, `WithMachineName`, `WithEnvironmentName`, `WithCorrelationId`.

```csharp
using (LogContext.PushProperty("CorrelationId", correlationId))
    Log.Information("Processing order {OrderId}", orderId);
```

**Tracing & Metrics (OpenTelemetry)**: `AddOpenTelemetry()` con `.WithTracing()/.WithMetrics()/.WithLogging()`; `ActivitySource` e `Meter` per servizio; W3C Trace Context propagation.

**Health Checks** (API/worker): `AddHealthChecks()`, endpoint `/health/ready` (verifica dipendenze) e `/health/live`.

## Native AOT

Abilita (`<PublishAot>true</PublishAot>`) solo quando il cold start è critico (serverless, CLI). Costo: vincoli stringenti.

- `[JsonSerializable]` su ogni tipo serializzato + `JsonSerializerContext`.
- Niente `Assembly.Load` dinamico né reflection-only.
- `[RequiresUnreferencedCode]`/`[RequiresDynamicCode]` diventano errori (con `TreatWarningsAsErrors`).
- Verifica che tutte le dipendenze siano AOT-ready.
