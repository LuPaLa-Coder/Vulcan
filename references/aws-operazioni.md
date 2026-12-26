# AWS — rotazione segreti, backup, DR e query sui log

## Secret Rotation Automatizzata

Per segreti con supporto nativo (RDS, Aurora, DocumentDB, Redshift): rotation automatica via CDK, nessuna Lambda custom richiesta.

```csharp
secret.AddRotationSchedule("RotationSchedule", new RotationScheduleOptions
{
    HostedRotation = HostedRotation.MysqlSingleUser(),
    AutomaticallyAfter = Duration.Days(30)
});
```

Per segreti custom (API key esterne) senza rotation nativa: Lambda dedicata con le 4 fasi standard del framework Secrets Manager (`createSecret`/`setSecret`/`testSecret`/`finishSecret`), triggerata da EventBridge su schedule. **Mai** rotation manuale via script eseguito a mano.

## Backup & Disaster Recovery

| Servizio | Backup | Recovery |
|---|---|---|
| **DynamoDB** | Point-in-time Recovery (PITR, 35gg) + on-demand backup | Restore a nuova tabella, mai in-place |
| **S3** | Versioning + Cross-Region Replication *quando* serve DR multi-region | Restore versione precedente o failover al bucket replica |
| **RDS/Aurora** | Automated backup (1-35gg) + snapshot manuali | Point-in-time restore o restore da snapshot a nuova istanza |
| **Lambda** | Codice in source control (Git); config in Parameter Store/Secrets Manager | Redeploy da CI/CD |
| **Secrets Manager** | Versioning nativo dei secret | Rollback tramite `UpdateSecretVersionStage` (sposta lo staging label `AWSCURRENT` sulla versione `AWSPREVIOUS`) |

**Multi-region**: attiva solo *quando* esiste un RTO/RPO esplicito che lo richiede (default single-region + backup è sufficiente per la maggior parte dei workload). DynamoDB Global Tables per multi-region attivo-attivo; S3 CRR per DR attivo-passivo.

### CloudWatch Logs Insights — Query Pronte

Query predefinite da usare in console CloudWatch → Logs Insights o via CLI:

#### Lambda

| Scenario | Query |
|---|---|
| Errori per funzione | `filter @level = "Error" \| stats count(*) by functionName` |
| Cold start count | `filter @message like /Init Duration/ \| stats count(*) as coldStarts by functionName` |
| Durata media per funzione | `filter @type = "REPORT" \| stats avg(@duration) as avgMs, max(@duration) as maxMs by functionName` |
| Memoria usata vs allocata | `filter @type = "REPORT" \| stats avg(@maxMemoryUsed) / 1048576 as avgMB, avg(@memorySize) as allocMB by functionName` |
| Timeout count | `filter @type = "REPORT" and @duration >= @memorySize * 1000 \| stats count(*) by functionName` |

#### API Gateway

| Scenario | Query |
|---|---|
| Top 10 endpoint per latenza | `filter @message like /Method request/ \| parse @message "HTTP Method: *, Resource Path: *" as httpMethod, path \| stats avg(@duration) as avgMs by httpMethod, path \| sort avgMs desc \| limit 10` |
| Errori 5xx per endpoint | `filter @status >= 500 \| stats count(*) as errorCount by @status, httpMethod, path \| sort errorCount desc` |
| 4xx per client IP | `filter @status >= 400 and @status < 500 \| stats count(*) by httpMethod, path, @status` |

#### DynamoDB

| Scenario | Query |
|---|---|
| Scan count (anti-pattern) | `filter @message like /Scan/ \| stats count(*) by tableName` |
| Errori throttling | `filter @message like /ProvisionedThroughputExceeded/ \| stats count(*) by tableName` |
| ItemCollectionMetrics (hot partition) | `filter @message like /ItemCollectionMetrics/ \| stats max(ItemCollectionSizeMax) by tableName` |

#### Performance Investigation

| Scenario | Query |
|---|---|
| Trova richieste più lente (ultimi 30 min) | `filter @type = "REPORT" \| sort @duration desc \| limit 20 \| display @timestamp, @requestId, @duration, @billedDuration` |
| Memory pressure | `filter @type = "REPORT" \| stats avg(@maxMemoryUsed) / avg(@memorySize) * 100 as memoryUtilPct by functionName \| filter memoryUtilPct > 80` |
| Init duration trend | `filter @type = "REPORT" and @initDuration > 0 \| stats avg(@initDuration) as avgInitMs, max(@initDuration) as maxInitMs, count(*) as samples by bin(1h)` |
