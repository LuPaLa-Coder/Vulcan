# Azure — OpenAI Service

## Azure OpenAI Service

Usa **Azure OpenAI Service** *quando* il progetto richiede integrazione LLM in produzione:
- Richiede compliance enterprise (data residency, network isolation, content filtering)
- Serve RBAC + Managed Identity integrato con il resto dell'infrastruttura Azure
- Serve provisioning via IaC (Bicep)

Usa **OpenAI diretta** per prototyping rapido senza vincoli Azure.

**Setup**

```csharp
// Program.cs — .NET 10 con Semantic Kernel
builder.Services.AddAzureOpenAIClient(builder.Configuration["AzureOpenAI:Endpoint"]!,
    new DefaultAzureCredential());

builder.Services.AddSingleton<IChatCompletionService>(sp =>
{
    var azureClient = sp.GetRequiredService<AzureOpenAIClient>();
    return new AzureOpenAIChatCompletionService(
        deploymentName: builder.Configuration["AzureOpenAI:Deployment"]!,
        azureOpenAIClient: azureClient);
});

builder.Services.AddKernel();
```

Verificare la firma esatta di `AzureOpenAIChatCompletionService` contro la versione di Semantic Kernel in uso — l'API dei connector SK cambia tra minor version.

```csharp
// Chat completions con content safety
public sealed class AiOrderService(
    IChatCompletionService chat,
    ILogger<AiOrderService> logger)
{
    public async Task<string> SummarizeOrderAsync(Guid orderId, string details, CancellationToken ct)
    {
        var prompt = $"""
            Summarize the following order in Italian, highlighting:
            - Total amount
            - Number of line items
            - Any special instructions

            Order {orderId}:
            {details}
            """;

        var response = await chat.GetChatMessageContentAsync(prompt, cancellationToken: ct);
        logger.LogInformation("AI summary generato per ordine {OrderId}, token usati: {Tokens}",
            orderId, response.Metadata?["Usage"]);
        return response.ToString();
    }
}
```

**Bicep: Azure OpenAI + Content Safety**

```bicep
resource openAi 'Microsoft.CognitiveServices/accounts@2024-04-01-preview' = {
  name: 'aoai-${projectName}'
  location: location
  kind: 'OpenAI'
  sku: { name: 'S0' }
  properties: {
    customSubDomainName: 'aoai-${projectName}'
    publicNetworkAccess: 'Disabled'  // Private endpoint only
    networkAcls: {
      defaultAction: 'Deny'
      virtualNetworkRules: [
        {
          id: vnetSubnet.id
          ignoreMissingVNetServiceEndpoint: false
        }
      ]
    }
  }
}

// Content filter per deployment
resource contentFilter 'Microsoft.CognitiveServices/accounts/raiPolicies@2024-04-01-preview' = {
  parent: openAi
  name: 'DefaultContentFilter'
  properties: {
    contentFilters: [
      { name: 'hate', severityThreshold: 'Medium', enabled: true }
      { name: 'sexual', severityThreshold: 'Medium', enabled: true }
      { name: 'selfharm', severityThreshold: 'Low', enabled: true }
      { name: 'violence', severityThreshold: 'Medium', enabled: true }
    ]
  }
}

// RBAC: Developer → Azure OpenAI User (no API key)
resource openAiRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(openAi.id, developerPrincipalId, 'Cognitive Services OpenAI User')
  scope: openAi
  properties: {
    principalId: developerPrincipalId
    roleDefinitionId: resourceId('Microsoft.Authorization/roleDefinitions', '5e0bd9bd-7b93-4f28-af87-19fc36ad61bd')
  }
}
```

**Anti-pattern Azure OpenAI**

| # | Pattern | Fix |
|---|---|---|
| AOAI1 | API key hardcoded o in appsettings | `DefaultAzureCredential` + RBAC "Cognitive Services OpenAI User" |
| AOAI2 | Nessun content filter configurato | Content filter obbligatorio; minimum: hate/sexual/violence |
| AOAI3 | Public endpoint senza WAF in produzione | `publicNetworkAccess: 'Disabled'` + Private Endpoint |
| AOAI4 | Prompt injection non gestita | Validazione input + content filter + rate limiting |
| AOAI5 | Retry illimitato su throttling | Polly con exponential backoff + jitter |
| AOAI6 | Logging senza mascheramento dati sensibili | PII detection prima del logging |
