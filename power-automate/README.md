# Intelligent Data — Power Automate Custom Connector

OpenAPI 2.0 (Swagger) specification for importing as a [Custom Connector](https://learn.microsoft.com/en-us/connectors/custom-connectors/) in Microsoft Power Automate / Power Apps.

## Operations

| Operation | Endpoint | Description |
|-----------|----------|-------------|
| Address Validation | `POST /api/address/validate` | Validate and standardize a postal address |
| Tax Validation | `POST /api/tax/validate` | Validate a tax ID (VAT, TIN, GST, etc.) |
| Bank Validation | `POST /api/bank/validate` | Validate a bank account, routing number, or IBAN |
| Business Lookup | `POST /api/businessregistration/lookup` | Look up business registration details |
| Sanctions Screening | `POST /api/prohibited/lookup` | Screen against 90+ global prohibited/watch lists |
| Director Check | `POST /api/disqualifieddirectors/validate` | Check if a person is a disqualified director |

## Import Instructions

1. Go to [Power Automate](https://make.powerautomate.com/) > **Data** > **Custom connectors**
2. Click **+ New custom connector** > **Import an OpenAPI file**
3. Upload `apiDefinition.swagger.json`
4. On the **Security** tab, verify API Key authentication is configured
5. Click **Create connector**
6. Create a new connection with your API key (starts with `svm`)

## Authentication

Uses API key authentication via the `apikey` HTTP header. Get your API key from the [Intelligent Data Portal](https://portal.smartvmapi.com/dashboard/api-keys).
