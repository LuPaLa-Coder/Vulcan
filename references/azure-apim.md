# Azure — API Management

## API Management — Azure APIM

Usa **Azure API Management** *quando* hai API pubbliche/partner con:
- Rate limiting / throttling per consumer
- API key / OAuth / subscription management
- Trasformazione richieste/risposte (XML↔JSON, header manipulation)
- Developer portal per terze parti
- Monetizzazione (piani a consumo)
- Versioning centralizzato + revisioning

**Non usare** per API interna con consumer unico — overhead di configurazione non giustificato.

**Bicep: APIM + Policy Rate Limiting**

```bicep
// api-version 2022-08-01 (GA) — verificare contro l'indice Bicep types corrente
// se è disponibile una GA più recente al momento dell'uso
resource apim 'Microsoft.ApiManagement/service@2022-08-01' = {
  name: 'apim-${projectName}'
  location: location
  sku: {
    name: 'Developer'  // Developer = dev/test (~$50/mese); Standard = prod (~$400/mese); Premium = HA/Enterprise
    capacity: 1
  }
  properties: {
    publisherEmail: publisherEmail
    publisherName: publisherName
  }
}

// Policy globale: rate limit + CORS
// Nota: multi-line string ''' ''' non supporta interpolazione Bicep.
// Usa concat() per inserire parametri dinamici.
resource globalPolicy 'Microsoft.ApiManagement/service/policies@2022-08-01' = {
  parent: apim
  name: 'policy'
  properties: {
    format: 'rawxml'
    value: concat('''
      <policies>
        <inbound>
          <rate-limit calls="100" renewal-period="60" />
          <rate-limit-by-key calls="1000" renewal-period="3600"
            counter-key="@(context.Request.Headers.GetValueOrDefault("Ocp-Apim-Subscription-Key","anonymous"))" />
          <cors>
            <allowed-origins>
              <origin>https://''', projectName, '''.com</origin>
            </allowed-origins>
            <allowed-methods>
              <method>GET</method>
              <method>POST</method>
              <method>PUT</method>
              <method>DELETE</method>
            </allowed-methods>
          </cors>
          <set-backend-service base-url="''', functionAppUrl, '''" />
        </inbound>
        <outbound>
          <set-header name="X-Response-Time" exists-action="override">
            <value>@(context.Elapsed.TotalMilliseconds.ToString())</value>
          </set-header>
          <jsonp callback-parameter-name="callback" />
        </outbound>
        <on-error>
          <set-status code="500" reason="Internal Server Error" />
          <set-body>{"error":"Internal server error"}</set-body>
        </on-error>
      </policies>
    ''')
  }
}

// API definition + version set
resource apiVersionSet 'Microsoft.ApiManagement/service/apiVersionSets@2022-08-01' = {
  parent: apim
  name: 'orders-api-versions'
  properties: {
    displayName: 'Orders API'
    versioningScheme: 'Segment'  // /v1/orders, /v2/orders
  }
}
```

**Policy Ricorrenti**

| Policy | Scenario |
|---|---|
| `rate-limit` | Limite per subscription key globale |
| `rate-limit-by-key` | Limite per client IP / header / claim JWT |
| `validate-jwt` | Validazione token in ingresso (Entra ID, OAuth) |
| `set-header` | Aggiunta/override header (CORS, security, tracing) |
| `set-backend-service` | Routing a backend diverso per operazione |
| `rewrite-uri` | URL rewrite (es. strip prefix) |
| `json-to-xml` / `xml-to-json` | Conversione formato per consumer legacy |

**Anti-pattern APIM**

| # | Pattern | Fix |
|---|---|---|
| APIM1 | APIM in dev senza motivo | Developer SKU per dev/test costa; Standard parte da ~$400/mese |
| APIM2 | Senza rate limiting su API pubblica | `rate-limit-by-key` obbligatorio |
| APIM3 | Subscription key in URL (`?subscription-key=`) | Header `Ocp-Apim-Subscription-Key` |
| APIM4 | Nessuna policy CORS | Esplicita `allowed-origins`, mai `*` in produzione |
