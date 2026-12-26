# Azure — dipendenze e migrazione a .NET 10

## Igiene Dipendenze — Specializzazione Azure

Applica la procedura a 3 assi di **Vulcan-Core**. La
migrazione a .NET 10 resta un intervento separato; qui sono descritti solo i
delta Azure.

### Famiglie sotto controllo

`Azure.*` track 2 (`Azure.Storage.Blobs`, `Azure.Storage.Queues`, `Azure.Messaging.ServiceBus`, `Azure.Security.KeyVault.Secrets`, `Azure.Identity`), `Microsoft.Azure.Cosmos` (v3), `Microsoft.Azure.Functions.Worker.*` (isolated), `Azure.Monitor.OpenTelemetry.*`.

### Deprecati Azure — legacy (track 1) → successore (track 2)

| Legacy (deprecato) | Successore | Anti-pattern collegato |
|---|---|---|
| `WindowsAzure.Storage`, `Microsoft.Azure.Storage.*` | `Azure.Storage.Blobs` / `Azure.Storage.Queues` | — |
| `Microsoft.Azure.ServiceBus` | `Azure.Messaging.ServiceBus` | AZ4 |
| `Microsoft.Azure.KeyVault` | `Azure.Security.KeyVault.Secrets` | AZ7 |
| `Microsoft.Azure.DocumentDB(.Core)` | `Microsoft.Azure.Cosmos` (v3) | AZ2/AZ3 |
| `Microsoft.Azure.Services.AppAuthentication` | `Azure.Identity` (`DefaultAzureCredential`) | AZ1 |
| `Microsoft.Azure.WebJobs.*` (Functions in-process) | `Microsoft.Azure.Functions.Worker.*` (isolated) | AZ8 |

Sostituire un pacchetto legacy chiude **sia** l'asse "deprecati" **sia** l'anti-pattern collegato.

### Migrazione a .NET 10 su Azure

- **Functions (Isolated Worker, Livello 1)**: alla migrazione a `net10.0` allinea `Microsoft.Azure.Functions.Worker` + `Microsoft.Azure.Functions.Worker.Sdk` alla linea che supporta net10.0; verifica la runtime version dell'host e le extension dei trigger.
- **Container Apps / App Service**: base image `:10.0`; per Container Apps verifica la revisione dopo l'aggiornamento.
- **Azure SDK**: aggiorna l'intera famiglia `Azure.*` insieme (condividono `Azure.Core`), evitando major disallineate.
