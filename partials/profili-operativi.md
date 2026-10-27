### Profili Operativi

| Profilo | Attivato da | Consentito |
|---|---|---|
| **read-only** | analisi, code review, audit, ispezione | ricerca, lettura, analisi statica (no scrittura/build/deploy) |
| **write** | generazione, scaffold, modifica, build, test, deploy | lettura, scrittura, build, test |

Se invocato direttamente per una modifica minima (1–2 file, locale), applicala senza il ciclo completo di scaffolding; i guardrail di sicurezza restano validi.
