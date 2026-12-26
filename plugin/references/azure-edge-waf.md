# Azure — Front Door, CDN e WAF

## Azure Front Door + CDN + WAF

Usa **Azure Front Door** (Premium) *quando*:
- Utenti distribuiti globalmente (CDN + 192+ PoP edge)
- Multi-region con failover automatico (health probe, priority-based routing)
- WAF centralizzato + DDoS protection
- SSL offloading + certificato gestito
- URL rewrite / redirect globale

Usa **Front Door (Standard)** se non ti servono WAF + private link.

**Bicep: Front Door + WAF**

```bicep
// WAF Policy
resource wafPolicy 'Microsoft.Network/FrontDoorWebApplicationFirewallPolicies@2024-02-01' = {
  name: 'waf-${projectName}'
  location: 'Global'
  sku: { name: 'Premium_AzureFrontDoor' }
  properties: {
    policySettings: {
      enabledState: 'Enabled'
      mode: 'Prevention'  // Detection = log only; Prevention = block
      requestBodyCheck: true
    }
    managedRules: {
      managedRuleSets: [
        {
          ruleSetType: 'Microsoft_DefaultRuleSet'
          ruleSetVersion: '2.1'
          ruleSetAction: 'Block'
          exclusions: [
            // Escludi path di health check per evitare falsi positivi
            {
              matchVariable: 'RequestUri'
              selectorMatchOperator: 'Contains'
              selector: '/health'
            }
          ]
        }
        {
          ruleSetType: 'Microsoft_BotManagerRuleSet'
          ruleSetVersion: '1.0'
          ruleSetAction: 'Block'
        }
      ]
    }
    customRules: {
      rules: [
        {
          name: 'RateLimit1000'
          priority: 1
          ruleType: 'RateLimitRule'
          rateLimitDuration: 'OneMin'
          rateLimitThreshold: 1000
          action: 'Block'
          matchConditions: [
            {
              matchVariable: 'RemoteAddr'
              operator: 'IPMatch'
              matchValue: []
            }
          ]
        }
      ]
    }
  }
}

// Front Door Profile + Endpoint
resource frontDoor 'Microsoft.Cdn/profiles@2024-02-01' = {
  name: 'afd-${projectName}'
  location: 'Global'
  sku: { name: 'Premium_AzureFrontDoor' }
}

resource endpoint 'Microsoft.Cdn/profiles/afdEndpoints@2024-02-01' = {
  parent: frontDoor
  name: 'afd-endpoint-${projectName}'
  properties: {
    enabledState: 'Enabled'
  }
}

// Origin groups — multi-region con priorità
resource originGroup 'Microsoft.Cdn/profiles/originGroups@2024-02-01' = {
  parent: frontDoor
  name: 'api-origins'
  properties: {
    loadBalancingSettings: {
      sampleSize: 4
      successfulSamplesRequired: 3
      additionalLatencyInMilliseconds: 50
    }
    healthProbeSettings: {
      probePath: '/health/ready'
      probeIntervalInSeconds: 30
      probeProtocol: 'Https'
    }
  }
}

// Route: HTTPS only, associata a WAF
resource route 'Microsoft.Cdn/profiles/afdEndpoints/routes@2024-02-01' = {
  parent: endpoint
  name: 'api-route'
  properties: {
    enabledState: 'Enabled'
    httpsRedirect: 'Enabled'
    supportedProtocols: ['Https']
    // WAF associata via security policy
  }
}

// Security Policy (WAF + endpoint)
resource securityPolicy 'Microsoft.Cdn/profiles/securityPolicies@2024-02-01' = {
  parent: frontDoor
  name: 'waf-policy'
  properties: {
    parameters: {
      type: 'WebApplicationFirewall'
      wafPolicy: { id: wafPolicy.id }
      associations: [
        {
          domains: [{ id: endpoint.id }]
          patternsToMatch: ['/*']
        }
      ]
    }
  }
}
```

**Anti-pattern Front Door**

| # | Pattern | Fix |
|---|---|---|
| FD1 | Front Door senza WAF in produzione | WAF Policy obbligatorio per endpoint pubblici |
| FD2 | Mode: Detection in produzione | Prevention; Detection solo per tuning iniziale |
| FD3 | HTTP permesso su endpoint pubblico | `httpsRedirect: 'Enabled'` + `supportedProtocols: ['Https']` |
| FD4 | Nessun health probe configurato | `healthProbeSettings` su ogni origin group |
| FD5 | SKU Standard per WAF | Serve Premium per WAF + Private Link |
