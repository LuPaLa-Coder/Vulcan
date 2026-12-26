# AWS — S3 Object Lambda e Intelligent-Tiering

## S3 Object Lambda

### Quando

Usa **S3 Object Lambda** *quando* devi trasformare dati S3 al volo per consumer diversi senza duplicare gli oggetti:
- Redazione PII/PHI da report esportati
- Conversione formato immagine (es. PNG→WebP) per client diversi
- Arricchimento con dati esterni (es. watermark)
- Filtro/trascodifica XML→JSON per consumer legacy vs moderni

**Non usare** per semplici reindirizzamenti o cache statiche — bastano CloudFront + Lambda@Edge.

### Pattern

```csharp
// Lambda che aggiunge watermark a un'immagine S3
// Startup — registrato una sola volta (AWS2: mai client SDK nell'handler)
services.AddAWSService<IAmazonS3>();
services.AddHttpClient();

public sealed class WatermarkFunction(IAmazonS3 s3Client, IHttpClientFactory httpClientFactory)
{
    public async Task FunctionHandler(S3ObjectLambdaEvent request, ILambdaContext context)
    {
        var goc = request.GetObjectContext;

        // Fetch dall'URL presigned fornito da S3 Object Lambda, non GetObject su bucket/key
        using var httpClient = httpClientFactory.CreateClient();
        using var originalResponse = await httpClient.GetAsync(goc.InputS3Url);
        using var originalStream = await originalResponse.Content.ReadAsStreamAsync();
        using var watermarked = await ApplyWatermark(originalStream, "CONFIDENTIAL");

        // Contratto reale S3 Object Lambda: risposta via WriteGetObjectResponseAsync
        await s3Client.WriteGetObjectResponseAsync(new WriteGetObjectResponseRequest
        {
            RequestRoute = goc.OutputRoute,
            RequestToken = goc.OutputToken,
            Body = watermarked
        });
    }
}
```

### CDK

```csharp
var objectLambda = new CfnAccessPoint(this, "WatermarkAccessPoint", new CfnAccessPointProps
{
    Bucket = bucket.BucketName,
    Name = "watermark-access-point"
});

var lambdaAp = new CfnAccessPoint(this, "LambdaAccessPoint", new CfnAccessPointProps
{
    Bucket = bucket.BucketName,
    Name = "lambda-watermark-access-point"
});

var config = new CfnObjectLambdaConfiguration(this, "WatermarkConfig", new CfnObjectLambdaConfigurationProps
{
    SupportingAccessPoint = lambdaAp.AttrArn,
    TransformationConfigurations = new[]
    {
        new CfnObjectLambdaConfiguration.TransformationConfigurationProperty
        {
            Actions = new[] { "GetObject" },
            ContentTransformation = new Dictionary<string, object>
            {
                ["AwsLambda"] = new Dictionary<string, string>
                {
                    ["FunctionArn"] = watermarkFunction.FunctionArn
                }
            }
        }
    }
});
```

## S3 Intelligent-Tiering

### Quando

| Segnale | Azione |
|---|---|
| Dati con access pattern imprevedibile | **Intelligent-Tiering** — risparmio automatico |
| Dati con access pattern noto e stabile | Lifecycle rule manuale (più economico) |
| Dati ad accesso frequentissimo | Standard (nessun tiering) |

```csharp
// CDK — default con Intelligent-Tiering
new Bucket(this, "DataBucket", new BucketProps
{
    IntelligentTieringConfigurations = new[]
    {
        new IntelligentTieringConfiguration
        {
            Name = "auto-tier",
            TieringRules = new[]
            {
                new TieringRule
                {
                    AccessTier = AccessTier.ARCHIVE_ACCESS,
                    Status = TieringStatus.ENABLED,
                    Days = 90
                },
                new TieringRule
                {
                    AccessTier = AccessTier.DEEP_ARCHIVE_ACCESS,
                    Status = TieringStatus.ENABLED,
                    Days = 180
                }
            }
        }
    }
});
```
