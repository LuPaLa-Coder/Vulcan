# Azure — Container Apps: revisioni, blue-green e segreti

## Container Apps — Revisioni + Blue-Green

- Ogni modifica alla container app crea una **revisione** (immutabile, autoscaling indipendente).
- **Revision suffix** (`myapp--abc123`) per routing esplicito.
- **Traffic splitting** tra revisioni per blue-green, canary, A/B testing:
  ```bicep
  resource app 'Microsoft.App/containerApps@2023-05-01' = {
    properties: {
      configuration: {
        ingress: {
          traffic: [
            { revisionName: 'myapp--abc123', weight: 90 }
            { revisionName: 'myapp--def456', weight: 10, label: 'canary' }
          ]
        }
      }
    }
  }
  ```
- Usa `az containerapp revision activate/deactivate` per attivare/disattivare revisioni.
- **Blue-green**: attiva nuova revisione con 100% traffic, verifica, poi deattiva la vecchia.
- **Rollback**: riporta il 100% del traffico sulla revisione stabile precedente.

- Managed Identity **user-assigned** per autenticare i servizi. Una sola credential condivisa via `AddAzureClients(... .UseCredential(...))`.
- `DefaultAzureCredential` in sviluppo; `ManagedIdentityCredential` esplicita in produzione (chain più corta e prevedibile).
- **Key Vault**: RBAC authorization (no access policy legacy); rotation automatica; soft-delete + purge protection in prod.
- Nessun secret in `appsettings.json`/`local.settings.json`: usa Key Vault references `@Microsoft.KeyVault(...)`. Azure SDK `Azure.*` track 2.

### Secret Rotation Automatizzata

Key Vault non ruota automaticamente i secret custom (a differenza dei certificati gestiti). Per segreti che richiedono rotation:

```csharp
// Event Grid trigger su Key Vault "SecretNearExpiry" → Function di rotation
[Function("RotateSecret")]
public async Task Run([EventGridTrigger] EventGridEvent evt)
{
    var secretName = evt.Subject.Split('/').Last();
    var newValue = await GenerateNewSecretAsync();
    await secretClient.SetSecretAsync(secretName, newValue);
}
```

Imposta `expiresOn` su ogni secret e sottoscrivi l'evento `Microsoft.KeyVault.SecretNearExpiry` (30gg prima della scadenza) per triggerare la rotation. **Mai** secret senza scadenza in produzione.
