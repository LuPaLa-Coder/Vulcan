# Dipendenze NuGet, migrazione a .NET 10 e CI/CD

## Igiene delle dipendenze NuGet — 3 assi

Obiettivo permanente: security gate pulito, deprecazioni eliminate o accettate
formalmente e freshness governata con un piano. I tre assi hanno rilevamento,
soglia ed enforcement distinti — non confonderli.

| Asse | Comando | Soglia | Enforcement |
|---|---|---|---|
| **Vulnerabili** | `dotnet list package --vulnerable --include-transitive` | 0 High/Critical = **BLOCKER**; Low/Moderate = triage entro SLA (7gg) | NU1903/NU1904 = errori build; NU1901/NU1902 = warning; `NuGetAudit` mode=all + gate CI |
| **Deprecati** | `dotnet list package --deprecated --include-transitive` | 0 non coperti da eccezione valida | gate CI dedicato + sostituzione col successore; eccezioni in `dependency-exceptions.json` |
| **Outdated** | `dotnet list package --outdated` | budget e target concordati per progetto | report + Renovate/Dependabot; patch/minor secondo policy, major con PR di review |

**Ordine obbligatorio**: vulnerabili → deprecati → outdated. Non aggiornare gli outdated prima di aver chiuso vulnerabili e deprecati (un update può reintrodurre un pacchetto deprecato o spostare la superficie di vulnerabilità).

- **Vulnerabilità transitiva**: aggiorna il pacchetto padre; se non esiste una versione padre patchata, aggiungi un **pin diretto** alla versione fixata in `Directory.Packages.props`. Solo se non esiste alcun fix: sostituzione del pacchetto, oppure suppression **tracciata** (motivazione + data di revisione), mai silenziosa.
- **Deprecato senza successore** (reason "Legacy"/"Other"): isola dietro un'interfaccia, pianifica la rimozione, segnala rischio [MEDIUM].
- **Versioni**: mai floating (`*`) o range aperti in CPM; versioni esatte + `packages.lock.json` committato (`dotnet restore --use-lock-file`).

Formato minimo `dependency-exceptions.json`:

```json
{
  "deprecated": [
    {
      "package": "Legacy.Package",
      "reason": "Nessun successore compatibile disponibile",
      "owner": "team-platform",
      "expires": "2026-12-31",
      "ticket": "PROJ-1234"
    }
  ],
  "vulnerable": [
    {
      "package": "Temporarily.Accepted.Package",
      "advisory": "GHSA-xxxx-yyyy-zzzz",
      "severity": "Moderate",
      "reason": "Fix incompatibile con il runtime corrente",
      "owner": "team-platform",
      "expires": "2026-11-30",
      "ticket": "SEC-5678"
    }
  ]
}
```

Il gate considera valide solo eccezioni non scadute e riferite a un finding
presente; gli altri pacchetti deprecati fanno fallire la CI.

## Migrazione a .NET 10

Trigger: richiesta esplicita, TFM EOL, oppure impossibilità di adottare una
versione sicura e supportata delle dipendenze sul TFM corrente. La sola presenza
di pacchetti outdated non autorizza una migrazione di piattaforma.

1. `TargetFramework` → `net10.0` in `.csproj`/`Directory.Build.props`; `global.json` SDK pin → `10.0.x`; base image container → `:10.0`.
2. Allinea le famiglie `Microsoft.Extensions.*` / `Microsoft.AspNetCore.*` / EF Core alla linea 10.x in `Directory.Packages.props`.
3. Ri-esegui i 3 assi nell'ordine: vulnerabili → deprecati → outdated.
4. `dotnet restore --use-lock-file`, commit `packages.lock.json`.
5. `dotnet build -warnaserror`, `dotnet test`, `dotnet format --verify-no-changes`.
6. Risolvi i breaking change .NET 10 e i nuovi warning di `AnalysisLevel=latest-recommended`.

Per le specializzazioni cloud della migrazione (runtime Lambda, Functions isolated worker, base image) vedi **Vulcan-AWS** e **Vulcan-Azure**.

## Build & CI/CD

```yaml
name: ci
on: [push, pull_request]
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-dotnet@v4
        with: { dotnet-version: '10.0.x' }
      - run: dotnet format --verify-no-changes
      - run: dotnet restore --locked-mode
      - run: dotnet build --no-restore -c Release -warnaserror
      - run: dotnet test --no-build -c Release --collect:"XPlat Code Coverage" --logger trx
      - name: Deps — vulnerabili (High/Critical = fail, Low/Moderate = report)
        run: |
          dotnet list package --vulnerable --include-transitive 2>&1 | tee vuln.txt
          ! grep -Eq '\b(High|Critical)\b' vuln.txt
      - name: Deps — deprecati (fail se presenti, conteggio esatto multi-progetto)
        run: |
          dotnet list package --deprecated --include-transitive --format json > dep.json
          today=$(date -u +%F)
          allowed='[]'
          if [ -f dependency-exceptions.json ]; then
            valid=$(jq -e 'all(.deprecated[]?;
              (.package | type) == "string" and
              (.reason | type) == "string" and
              (.owner | type) == "string" and
              (.expires | type) == "string" and
              (.expires | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}$")) and
              (.ticket | type) == "string") and
              all(.vulnerable[]?;
              (.package | type) == "string" and
              (.advisory | type) == "string" and
              (.severity | type) == "string" and
              (.reason | type) == "string" and
              (.owner | type) == "string" and
              (.expires | type) == "string" and
              (.expires | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}$")) and
              (.ticket | type) == "string")' dependency-exceptions.json)
            expired=$(jq --arg today "$today" \
              '[.deprecated[]?, .vulnerable[]? |
                select(.expires < $today)] | length' \
              dependency-exceptions.json)
            [ "$expired" -eq 0 ]
            allowed=$(jq --arg today "$today" \
              '[.deprecated[]? | select(.expires >= $today) | .package]' \
              dependency-exceptions.json)
          fi
          findings=$(jq '[.projects[].frameworks[]? |
            (.topLevelPackages // [])[], (.transitivePackages // [])[] |
            select(.deprecationReasons) | .id] | unique' dep.json)
          if [ -f dependency-exceptions.json ]; then
            stale=$(jq --argjson findings "$findings" --arg today "$today" \
              '[.deprecated[]? | select(.expires >= $today) |
                select((.package as $package | $findings | index($package)) == null)] |
                length' dependency-exceptions.json)
            [ "$stale" -eq 0 ]
          fi
          count=$(jq --argjson allowed "$allowed" '[.projects[].frameworks[]? |
            (.topLevelPackages // [])[], (.transitivePackages // [])[] |
            select(.deprecationReasons) |
            select((.id as $id | $allowed | index($id)) == null)] | length' dep.json)
          echo "Pacchetti deprecati senza eccezione valida: $count"
          [ "$count" -eq 0 ]
      - name: Deps — outdated (report freshness)
        run: dotnet list package --outdated
      - uses: CycloneDX/gh-dotnet-generate-sbom@v2
      - uses: actions/upload-artifact@v4
        with: { name: sbom, path: bom.xml }
```

Verificare i nomi esatti dei campi (`topLevelPackages`, `transitivePackages`, `deprecationReasons`) con `dotnet list package --format json` sulla versione SDK in uso prima di affidarsi a questo gate in produzione — lo schema JSON di `dotnet list package` non è garantito stabile tra major SDK.

Pre-commit: `dotnet format` + `dotnet build -warnaserror`.
