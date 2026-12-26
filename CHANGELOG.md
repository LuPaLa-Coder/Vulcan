# Vulcan Release History

## [Unreleased]

### Prompt più leggeri
- Core, AWS, Azure e Patterns tengono le regole sempre valide e la scelta dei
  pattern; template e temi specialistici stanno in `references/`, letti al bisogno.
  Prompt ridotti del 35-61%, senza perdita di contenuto.
- `install.sh` accoda i file citati: gli altri host ricevono lo stesso contenuto.
- CI: limite per file da 900 righe / 44 KB a 600 righe / 28 KB, controllo che
  `plugin/` sia allineato ai sorgenti e che ogni file citato esista.
- Installer e plugin Claude Code portati da `3.4.4` a `3.5.0`.

### Prove da consegnare e casi limite
- Core, AWS, Azure e Patterns chiedono nel rapporto il test rosso, la fonte dei
  fatti sul framework e, per i lavori di velocità, la misura prima/dopo.
- Aggiunta una lista di casi limite da coprire: cicli, omonimi e overload, record
  danneggiati, scritture interrotte, chiamanti di funzioni condivise.
- Blocco condiviso in `partials/prove-consegna.md`.
- Installer e plugin Claude Code portati da `3.4.3` a `3.4.4`.

### Contesto ridotto nel plugin Claude Code
- Core, Patterns, AWS e Azure dichiarano `Read, Edit, Write, Grep, Glob, Bash`
  invece di ereditare tutti i tool dell'host: circa 20k token in meno a turno
  con molti server MCP configurati.
- Installer e plugin Claude Code portati da `3.4.2` a `3.4.3`.

### Native Fast Path
- Gli agenti non sono più l'unico percorso: Vulcan-Dispatch risponde `NATIVE`
  per modifiche piccole e locali (max 1–2 file, nessun segnale SCA/cloud/pattern).
- Aggiunte regole `NATIVE_HINT` e `NATIVE_FALLBACK` in `routing-rules.tsv` e casi
  RC-D25..D30 (positivi e negativi) negli eval; `NATIVE_EXCLUDE` esclude
  richieste di creazione/scaffolding.
- `docs/usage.md`: nuova sezione «Quando NON serve un agente».

## [2026.10.14.0] - 2026-10-14

### Vulcan-Dispatch
- Su host in `delegation-mode: handoff` (plugin Claude Code, Copilot CLI) Dispatch
  restituisce l'handoff e il chiamante spawna lo specialista; description,
  Quick Route e casi RC-D1..D3 sono allineati a questo comportamento.
- L'handoff si chiude con la sezione «Azione per il chiamante»: spawn dello
  specialista, build/test, `vulcan:Vulcan-SCA` obbligatorio, poi review Anubis.
- Aggiunte asserzioni eval sulla nuova sezione.
- Tutti i sei agenti sono riallineati alla versione `2026.10.14.0`.
- Installer e plugin Claude Code portati da `3.4.1` a `3.4.2`: la versione del
  plugin è quella mostrata dall'host, gli agenti restano su versione a data.

## [2026.10.7.1] - 2026-10-07

### Dependency health proporzionata
- Separati security gate, health gate e freshness: High/Critical restano
  blocker, mentre outdated e deprecati residui richiedono policy, owner e piano.
- La presenza di outdated non forza più la migrazione del TFM; .NET 10 resta un
  intervento separato per EOL, incompatibilità o richiesta esplicita.
- Aggiunto il partial condiviso `dependency-health-policy` a Core, AWS, Azure e
  SCA.

### Vulcan-Patterns
- `OrderNotifier` usa `TimeProvider` invece di `DateTimeOffset.UtcNow`.
- La stampede protection usa single-flight con `Lazy<Task<T>>` e rimuove sempre
  le chiavi completate da `_inflight`.
- Patterns adotta i partial comuni di guardrail e profili operativi.

### Validazione
- Aggiunti casi eval per fallback Core e precedenza modernizzazione su segnali
  cloud.
- Tutti i sei agenti sono riallineati alla versione `2026.10.7.1`.
- Installer aggiornato da `3.4.0` a `3.4.1`.

## [2026.10.7.0] - 2026-10-07

### Capability e delega verificabili
- Aggiunta `contracts/host-capabilities.tsv` come fonte di verità per profilo
  frontmatter, modalità di delega e tool disponibile sui sei host.
- L'installer 3.4.0 inietta un `Host Capability Contract` in Dispatch e SCA.
- Dispatch usa delega nativa su Claude Code/OpenCode e handoff strutturato sugli
  host dove l'installer non può garantire una primitive di delega.

### Contratti Dispatch e SCA
- Risolta la contraddizione sulle API generiche: senza segnali cloud il target è
  Vulcan-Core; la domanda è riservata a segnali AWS/Azure conflittuali.
- Vulcan-SCA non modifica direttamente file di progetto e non dichiara revert
  automatici non confermati.
- High/Critical non vengono mai soppressi automaticamente; uno stallo termina
  come BLOCKER.

### Eval e CI
- Aggiunti routing rules e casi P0 machine-readable.
- Sostituito il placeholder CI con `scripts/run-contract-evals.sh`.
- Il gate README verifica tutti gli agenti reali e il link checker risolve i
  link relativamente al documento.

## [2026.9.8.0] - 2026-09-08

### Vulcan-Patterns — scorporo reale (non più uno skeleton)
Vulcan-Core scende da ~1091 a 642 righe: CQRS, SignalR, GraphQL, Feature Flags, Distributed Caching e Performance Profiling vivono ora per intero in Vulcan-Patterns (499 righe), non più duplicati né linkati. Le rispettive tabelle anti-pattern (CQRS1-5, SIG1-5, GQL1-5, FF1-3, PROF1-3) sono complete in Patterns con il proprio prefisso di famiglia; il catalogo generico NET1-33 resta su Vulcan-Core, invariato. La Quick Route di Core è stata reindicizzata: le voci CQRS/Event Sourcing, real-time/WebSocket, GraphQL, feature flags, profiling/benchmark e caching distribuita delegano ora a Vulcan-Patterns.

### Fix onesti (verificati nel codice, non solo dichiarati)
- C6 (AWS): S3 Object Lambda usa il contratto reale `WriteGetObjectResponseAsync` con client iniettato via DI, non `new AmazonS3Client()` nell'handler
- C9 (Azure): mocking Cosmos DB corretto su `ReadItemAsync<T>` (non `GetItemAsync`, che non esiste sull'SDK)
- C10 (Azure): Semantic Kernel registrato con istanza `AzureOpenAIClient` risolta da DI, non una factory lambda inesistente
- C11 (Patterns): rimossa l'API HotChocolate inesistente `DefaultQueryDsl`, sostituita con `AddMaxExecutionDepth(10)`
- C12 (AWS): LocalStack testcontainer configurato via `WithEnvironment("SERVICES", ...)`, non `WithServices(...)`
- C13 (Core): gate CI deprecati basato su conteggio JSON esatto (`dotnet list package --format json` + `jq`), non un grep che dà falso verde
- C14 (Patterns): annotata la versione minima di BenchmarkDotNet (0.14+) richiesta per `RuntimeMoniker.Net100`
- C15 (Azure): API version APIM pinnata a una GA (`2022-08-01`), non più una preview in un template "production-ready"
- Rimosso il blocco "Fase 3 Enforcement Tracker" rimasto nel prompt di produzione di Vulcan-Core invece di tradursi in fix reali

### Enforcement
- Vulcan-SCA: `tools` ristretto a `["read", "bash"]` — enforcement reale del profilo read-only dichiarato
- Rimosso il campo `model` da tutti gli agenti Vulcan: il modello lo sceglie l'utente (ereditato dalla sessione)

### Blocchi condivisi
Nuova cartella `partials/` con 2 blocchi canonici realmente comuni a Core/AWS/Azure — Guardrail Operativi (i due bullet base) e Profili Operativi (tabella read-only/write) — con `scripts/sync-partials.sh` per la sincronizzazione e un job CI `partials-drift` che blocca la ri-divergenza silenziosa. Vulcan-SCA e Vulcan-Dispatch restano fuori: il loro contenuto guardrail/profili è bespoke per design, non un'estensione del nucleo comune.

### Contenuto aggiunto
- F1 (AWS): tabella Backup/DR aggiunta a Vulcan-AWS, in simmetria con Vulcan-Azure — inclusa la procedura di rollback reale di Secrets Manager via `UpdateSecretVersionStage`
- F2 (AWS/Azure): pattern di secret rotation automatizzata su entrambi i provider
- F3 (Core): nota su .NET Aspire in produzione (`aspire publish`), non solo in sviluppo
- F6 (Azure): sezione Azure AD B2C / Microsoft Entra External ID su Vulcan-Azure
- F8 (AWS/Azure): checkov/tfsec come complemento a cdk-nag/PSRule per stack Terraform

## [2026.8.5.0] - 2026-08-05

### Vulcan-Dispatch (v2026.8.5.0)
**New**: Entry point routing agent. Automatically detects target (Generic/AWS/Azure) and task type (code-gen, SCA), then delegates to the correct Vulcan agent.
- Agent routing with signal detection
- Multi-step task orchestration (code-gen → SCA → handoff)
- Integrated handoff to external services (code review, security audit)

### Vulcan-Core (v2026.8.5.0)
Core .NET development agent for provider-agnostic, cloud-agnostic scenarios.
- Generic APIs (REST, Minimal APIs, gRPC)
- Storage choices (LiteDB, SQLite, PostgreSQL, MongoDB)
- Anti-pattern encyclopedia (async, performance, supply-chain, design)
- Observability (Serilog, OpenTelemetry)
- Quality Gates (security, coverage, static analysis)

### Vulcan-AWS (v2026.8.5.0)
AWS cloud-native agent for Lambda, DynamoDB, CDK, EventBridge Pipes, and more.
- Lambda Powertools, Native AOT cold-start optimization
- DynamoDB single-table design and TTL/Streams patterns
- CDK with cdk-nag guardrails
- LocalStack testing, X-Ray tracing
- S3 Object Lambda for data transformation

### Vulcan-Azure (v2026.8.5.0)
Azure cloud-native agent for Functions, Cosmos DB, Bicep, Durable Functions.
- Managed Identity, Key Vault, Default Azure Credential
- Cosmos DB NoSQL patterns and partitioning
- Durable Functions catalog (human approval, fanout)
- Bicep IaC, blue-green deployment, WAF, APIM
- Azurite + Cosmos DB Emulator for local testing

### Vulcan-SCA (v2026.8.5.0)
Software Composition Analysis agent for NuGet dependency security and health.
- Vulnerability scanning (NU1903, NU1904 critical; NU1901/NU1902 moderate)
- Deprecation detection and upgrade guidance
- Outdated package detection with lock-file management
- Remediation loop (scan → fix via Vulcan-Core → re-scan, max 10 iterations)
- Zero-tolerance policy: 0 vulnerabili · 0 deprecati · 0 outdated

---

## Version Scheme

Versions follow the format `YYYY.M.G.N`:
- **YYYY**: Year (e.g., 2026)
- **M**: Month (e.g., 8 = August)
- **G**: General release counter (e.g., 5)
- **N**: Patch counter (e.g., 0)

Example: `2026.8.5.0` = August 2026, 5th general release, 0th patch.

---

## Planned Releases

### [3.0] Fase 1 + Fase 2 — Riallineamento e Verifica Automatica
- Sync agent visibility (SCA, Dispatch added to routing tables)
- CI/CD validation (lint-agents, link-check, sync-check, size-budget)
- Regression checks (RC-1..57 converted to executable evals)

### [3.1] Fase 3 — Bonifica Snippet e Enforcement
- Fix 13 non-compilant snippets (C1-C15)
- Add `tools:` and `model:` declarations in frontmatter
- Compilable sample code in `samples/`

### [3.2] Fase 4 — Rifattorizzazione Strutturale
- Scorporamento di Vulcan-Core (split into Core + Patterns)
- Unified block system (shared Livello 1, Guardrail, Profili Operativi)
- Anti-pattern renumbering (NET1-33 prefix)
- Residual content (F1-F8: DR, secrets rotation, Aspire, B2C, checkov/tfsec)
