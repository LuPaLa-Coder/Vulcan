# Azure — AD B2C ed Entra External ID

## Azure AD B2C / Microsoft Entra External ID

Usa **Azure AD B2C** o **Microsoft Entra External ID** *quando* servono:
- Login social (Google, Facebook, Apple, Microsoft)
- Login con email/OTP
- Flussi di registrazione personalizzati
- Identity provider esterni (SAML, OIDC)

**Non usare** per autenticazione interna tra servizi Azure — lì basta Managed Identity.

```csharp
// Program.cs
builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddMicrosoftIdentityWebApi(options =>
    {
        builder.Configuration.Bind("AzureAdB2C", options);
    },
    options => builder.Configuration.Bind("AzureAdB2C", options));

// Endpoint protetto
app.MapGet("/api/me", (ClaimsPrincipal user) =>
    Results.Ok(new { user.Identity?.Name, Claims = user.Claims.Select(c => new { c.Type, c.Value }) }))
    .RequireAuthorization();
```
