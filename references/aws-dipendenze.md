# AWS — dipendenze e migrazione a .NET 10

## Igiene Dipendenze — Specializzazione AWS

Applica la procedura a 3 assi di **Vulcan-Core**. La
migrazione a .NET 10 resta un intervento separato; qui sono descritti solo i
delta AWS.

### Famiglie sotto controllo

`AWSSDK.*` (SDK v3 modulare), `Amazon.Lambda.Core`, `Amazon.Lambda.Serialization.SystemTextJson`, `Amazon.Lambda.RuntimeSupport`, `Amazon.Lambda.Annotations`, `AWS.Lambda.Powertools.*`, `Amazon.CDK.Lib`.

### Deprecati AWS — legacy → successore

| Legacy (deprecato) | Successore | Nota |
|---|---|---|
| `AWSSDK` monolitico (v2) | `AWSSDK.*` modulari (v3) | installa solo i moduli usati (`AWSSDK.DynamoDBv2`, `AWSSDK.S3`, …) |
| `Amazon.Lambda.Serialization.Json` (Newtonsoft) | `Amazon.Lambda.Serialization.SystemTextJson` | richiesto per source-gen/AOT |
| `Amazon.CDK` (CDK v1, EOL) | `Amazon.CDK.Lib` (CDK v2) | CDK v1 fuori supporto: migrazione = BLOCKER |

Sostituire questi pacchetti chiude sia l'asse "deprecati" sia gli anti-pattern **AWS9/AWS10**.

### Migrazione a .NET 10 su Lambda

- Il **runtime gestito** segue i rilasci .NET con ritardo: verifica se esiste il managed runtime `dotnetN` per la major target. In assenza usa **container image** (base `public.ecr.aws/lambda/dotnet`) oppure **custom runtime `provided.al2023`** (AOT con `Amazon.Lambda.RuntimeSupport`).
- **ARM64/Graviton** resta il default anche dopo l'aggiornamento.
- Aggiorna in modo coerente TFM (`.csproj`), base image (Dockerfile) e `Runtime.*` nello stack `Amazon.CDK.Lib`.

### Outdated + AOT

Su Lambda AOT (`provided.al2023`) ogni aggiornamento "outdated" deve restare **AOT-ready**: un update che introduce trim/AOT warning (reflection, serializzatori dinamici) è un **BLOCKER** per l'AOT → mantieni la versione compatibile o sostituisci il pacchetto, non disabilitare l'AOT.
