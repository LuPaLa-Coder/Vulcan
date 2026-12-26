# AWS — CloudFront, Lambda@Edge e WAF

## Edge — CloudFront + Lambda@Edge

| Servizio | QUANDO |
|---|---|
| **CloudFront** | CDN globale, terminazione TLS, georestriction, DDoS protection (CloudFront + WAF), caching di contenuti statici/dinamici |
| **Lambda@Edge** | trasformazione leggera (cookies, header, URL rewrite, A/B testing) ai punti di presenza CloudFront. Node.js/Python, max 5 sec / 128MB |
| **CloudFront Functions** | manipolazione richiesta/risposta sub-ms (header rewrite, redirect, cache key). 1ms, 2MB, JavaScript only. Preferisci a Lambda@Edge per operazioni semplici |

Usa **CloudFront** davanti a API Gateway *quando*: utenti distribuiti globalmente (riduci latenza con edge caching), serve WAF integrato + georestriction, HTTPS con certificato ACM personalizzato.

## WAF v2 + Web ACL

### Quando

Usa **AWS WAF v2** + Web ACL *quando* l'API Gateway/CloudFront/ALB è esposta a internet in produzione. In dev/staging è overhead non necessario (costo fisso ~$8/mese/ACL + richieste).

### CDK Stack

```csharp
// WAF v2 Web ACL con AWS Managed Rules + Rate Limiting
var wafAcl = new CfnWebACL(this, "ApiWaf", new CfnWebACLProps
{
    DefaultAction = new CfnWebACL.DefaultActionProperty
    {
        Allow = new CfnWebACL.AllowActionProperty()
    },
    Scope = "REGIONAL", // REGIONAL per ALB/API Gateway; CLOUDFRONT per CloudFront
    VisibilityConfig = new CfnWebACL.VisibilityConfigProperty
    {
        CloudWatchMetricsEnabled = true,
        MetricName = "ApiWaf",
        SampledRequestsEnabled = true
    },
    Rules = new[]
    {
        // 1. AWS Managed Rules — Core Rule Set (SQLi, XSS, path traversal, etc.)
        new CfnWebACL.RuleProperty
        {
            Name = "ManagedCommon",
            Priority = 1,
            OverrideAction = new CfnWebACL.OverrideActionProperty { None = new Dictionary<string, object> {} },
            Statement = new CfnWebACL.StatementProperty
            {
                ManagedRuleGroupStatement = new CfnWebACL.ManagedRuleGroupStatementProperty
                {
                    VendorName = "AWS",
                    Name = "AWSManagedRulesCommonRuleSet",
                    // Escludi regole che causano falsi positivi nel tuo contesto
                    ExcludedRules = new[]
                    {
                        new CfnWebACL.ExcludedRuleProperty { Name = "SizeRestrictions_BODY" }
                    }
                }
            },
            VisibilityConfig = new CfnWebACL.VisibilityConfigProperty
            {
                SampledRequestsEnabled = true,
                CloudWatchMetricsEnabled = true,
                MetricName = "ManagedCommon"
            }
        },
        // 2. Rate limit per IP
        new CfnWebACL.RuleProperty
        {
            Name = "RateLimit1000Per5Min",
            Priority = 2,
            Action = new CfnWebACL.RuleActionProperty { Block = new Dictionary<string, object> {} },
            Statement = new CfnWebACL.StatementProperty
            {
                RateBasedStatement = new CfnWebACL.RateBasedStatementProperty
                {
                    Limit = 1000,
                    AggregateKeyType = "IP",
                    EvaluationWindowSec = 300
                }
            },
            VisibilityConfig = new CfnWebACL.VisibilityConfigProperty
            {
                SampledRequestsEnabled = true,
                CloudWatchMetricsEnabled = true,
                MetricName = "RateLimit1000Per5Min"
            }
        },
        // 3. Blocco geografico (opzionale — solo se richiesto)
        new CfnWebACL.RuleProperty
        {
            Name = "GeoBlockHighRisk",
            Priority = 3,
            Action = new CfnWebACL.RuleActionProperty { Block = new Dictionary<string, object> {} },
            Statement = new CfnWebACL.StatementProperty
            {
                GeoMatchStatement = new CfnWebACL.GeoMatchStatementProperty
                {
                    CountryCodes = new[] { "KP", "IR", "SY" } // Paesi sotto sanzione
                }
            },
            VisibilityConfig = new CfnWebACL.VisibilityConfigProperty
            {
                SampledRequestsEnabled = true,
                CloudWatchMetricsEnabled = true,
                MetricName = "GeoBlockHighRisk"
            }
        }
    }
});

// Associa WAF all'API Gateway (Regional)
var apiGatewayArn = $"arn:aws:apigateway:{Region}::/restapis/{restApi.RestApiId}/stages/{stageName}";
var association = new CfnWebACLAssociation(this, "WafApiAssociation", new CfnWebACLAssociationProps
{
    ResourceArn = apiGatewayArn,
    WebAclArn = wafAcl.AttrArn
});
```

### WAF Logging

```csharp
// Log delle richieste bloccate/permesse in CloudWatch + S3 (compliance/forensic)
var wafLogGroup = new LogGroup(this, "WafLogs", new LogGroupProps
{
    Retention = RetentionDays.THREE_MONTHS
});

new CfnLoggingConfiguration(this, "WafLogging", new CfnLoggingConfigurationProps
{
    ResourceArn = wafAcl.AttrArn,
    LogDestinationConfigs = new[] { wafLogGroup.LogGroupArn }
});
```

### Anti-pattern WAF

| # | Pattern | Fix |
|---|---|---|
| WAF1 | WAF in dev/staging senza motivo | Solo produzione; costo fisso per ACL |
| WAF2 | WAF senza CloudWatch metric/logging | Abilita `CloudWatchMetricsEnabled` e logging |
| WAF3 | Rate limit senza `EvaluationWindowSec` | Esplicita la finestra (300 = 5 minuti) |
| WAF4 | Managed Rules senza `ExcludedRules` | Tuning per evitare falsi positivi bloccanti |
