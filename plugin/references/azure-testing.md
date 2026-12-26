# Azure — testing

## Testing Cloud-Native Azure

### Mocking SDK Azure

Usa **Moq** (o NSubstitute) per mockare i client Azure SDK:

```csharp
var mockCosmosClient = new Mock<CosmosClient>();
var mockContainer = new Mock<Container>();
var mockResponse = new Mock<ItemResponse<MyItem>>();
mockResponse.Setup(r => r.Resource).Returns(new MyItem());
mockContainer.Setup(x => x.ReadItemAsync<MyItem>(
        It.IsAny<string>(), It.IsAny<PartitionKey>(), null, default))
    .ReturnsAsync(mockResponse.Object);
```

### Integration test con Azurite + Cosmos DB Emulator

```yaml
# docker-compose.yml per test
services:
  azurite:
    image: mcr.microsoft.com/azure-storage/azurite:latest
    ports: ["10000:10000", "10001:10001", "10002:10002"]
  cosmos-emulator:
    image: mcr.microsoft.com/cosmosdb/linux/azure-cosmos-emulator:latest
    ports: ["8081:8081"]
```

```csharp
// TestContainers per test .NET
var azurite = new AzuriteBuilder().Build();
await azurite.StartAsync();
```

### IaC testing

- **PSRule for Azure**: validazione delle risorse Bicep/ARM contro le best practice Well-Architected:
  ```bash
  Install-Module -Name PSRule.Rules.Azure
  Export-AzRuleTemplateData -TemplateFile infra/main.bicep | Invoke-PSRule -Module PSRule.Rules.Azure
  ```
- Per stack **Terraform** (se non Bicep): **checkov** o **tfsec** come complemento equivalente a PSRule for Azure.
- **ARM-TTK** (Template Test Toolkit): validazione strutturale dei template ARM/Bicep.
