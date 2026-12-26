# Azure — backup e disaster recovery

## Backup & Disaster Recovery

**Strategie per servizio**

| Servizio | Backup | Recovery |
|---|---|---|
| **Cosmos DB** | Continuous backup (7-30gg, configurabile) | Point-in-time restore via `Restore-AzCosmosDBAccount` |
| **Azure SQL** | Automatico 7-35gg, long-term retention (LTR) fino a 10 anni | Geo-restore o restore point-in-time |
| **Functions** | Codice in source control (Git); config in Key Vault | Redeploy da CI/CD + restore config |
| **Blob Storage** | Soft delete + versioning + immutability | Restore blob version o punto nel tempo |
| **Key Vault** | Soft delete + purge protection (obbligatorio in prod) | Recovery oggetti pre-delete |

```bicep
// Cosmos DB continuous backup
resource cosmosDb 'Microsoft.DocumentDB/databaseAccounts@2024-02-15-preview' = {
  properties: {
    backupPolicy: {
      type: 'Continuous'
      continuousModeProperties: { tier: 'Continuous30Days' } // o Continuous7Days
    }
  }
}

// Key Vault soft delete + purge protection
resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  properties: {
    enableSoftDelete: true
    enablePurgeProtection: true  // Obbligatorio in prod: impedisce eliminazione forzata
    softDeleteRetentionInDays: 90
  }
}
```
