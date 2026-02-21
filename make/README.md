# Intelligent Data — Make (Integromat) Custom App

Custom app for [Make](https://www.make.com/) (formerly Integromat) that integrates with the apexanalytix Intelligent Data API.

## Modules

| Module | Endpoint | Description |
|--------|----------|-------------|
| Address Validation | `POST /api/address/validate` | Validate and standardize a postal address |
| Tax Validation | `POST /api/tax/validate` | Validate a tax ID (VAT, TIN, GST, etc.) |
| Bank Validation | `POST /api/bank/validate` | Validate a bank account, routing number, or IBAN |
| Business Lookup | `POST /api/businessregistration/lookup` | Look up business registration details |
| Sanctions Screening | `POST /api/prohibited/lookup` | Screen against 90+ global prohibited/watch lists |
| Director Check | `POST /api/disqualifieddirectors/validate` | Check if a person is a disqualified director |

## Installation

1. In Make, go to **Custom apps** (or use the Make Developer Hub)
2. Create a new app and import `app.json`
3. Import `base.json` as the base configuration
4. Import the connection from `connections/apiKey.json`
5. Import each module from `modules/*.json`
6. Configure your API key in the connection settings

## Authentication

All modules use API key authentication via the `apikey` HTTP header. Get your API key from the [Intelligent Data Portal](https://portal.smartvmapi.com/dashboard/api-keys).
