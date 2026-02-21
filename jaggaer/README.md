# Intelligent Data API -- Jaggaer Integration

Integrate the [Intelligent Data API](https://portal.smartvmapi.com) by apexanalytix with Jaggaer Supplier Management for automated supplier data validation and enrichment. Validate addresses, tax IDs, bank accounts, business registrations, sanctions screening, and disqualified directors within Jaggaer procurement workflows.

## Getting an API Key

1. Visit [portal.smartvmapi.com](https://portal.smartvmapi.com) and create an account.
2. Choose a subscription plan (Free tier includes 100 API calls/month).
3. Navigate to **API Keys** in the portal dashboard.
4. Copy your API key (starts with `svm`). Keep it confidential.

## Architecture Overview

```
Jaggaer                     Integration Gateway / Middleware     Intelligent Data API
+-------------------+       +-------------------------------+   +------------------------+
| Supplier Onboard  |------>| Jaggaer Integration Gateway   |-->| POST /api/address/     |
| Profile Update    |       | or MuleSoft / Boomi           |   |      validate          |
| Periodic Review   |------>| middleware                    |-->| POST /api/tax/validate |
|                   |       |                               |-->| POST /api/bank/        |
|                   |<------| Transform & write-back        |<--|      validate          |
+-------------------+       +-------------------------------+   +------------------------+
```

## Setup

### Option 1: External Validation in Jaggaer Supplier Management

1. **Log in** to Jaggaer as an administrator.
2. Navigate to **Administration > Supplier Management > External Validations**.
3. **Create a new external validation service**:
   - **Name**: `Intelligent Data API`
   - **Service URL**: `https://api.smartvmapi.com`
   - **Authentication**: Custom Header
   - **Header Name**: `apikey`
   - **Header Value**: your API key (`svm...`)
4. **Configure validation types**:
   - Address Validation: `/api/address/validate`
   - Tax ID Validation: `/api/tax/validate`
   - Bank Account Validation: `/api/bank/validate`
   - Sanctions Screening: `/api/prohibited/lookup`
   - Directors Check: `/api/disqualifieddirectors/validate`
5. **Map fields** from Jaggaer supplier records to API request fields (see Field Mapping section below).
6. **Test** the connection using the built-in test utility.

### Option 2: Jaggaer Integration Gateway

1. Navigate to **Administration > Integration Gateway** in Jaggaer.
2. **Add a new connector**:
   - Import the connector definition from `integration-config.json` or configure manually.
   - **Connector Type**: REST
   - **Base URL**: `https://api.smartvmapi.com`
   - **API Key**: your Intelligent Data API key
3. **Configure operations** for each API endpoint.
4. **Set up workflow triggers** to invoke the connector during supplier onboarding and profile updates.
5. **Map response fields** back to Jaggaer supplier custom attributes.

### Option 3: Supplier Onboarding Workflow with Validation Step

1. Navigate to **Administration > Workflow Configuration > Supplier Onboarding**.
2. **Add a new workflow step** of type "External Validation":
   - **Step Name**: `Intelligent Data Validation`
   - **Position**: After Form Submission
   - **Block on Failure**: Yes (for sanctions and directors checks)
   - **Failure Action**: Route to Review Queue and notify Category Manager
3. **Configure the validation endpoints** per the endpoint list in `integration-config.json`.
4. **Set up conditional re-validation** for profile updates (only re-validate changed fields).

### Option 4: Middleware Orchestration (MuleSoft / Boomi)

For complex transformation or multi-system orchestration, route through middleware.

**MuleSoft Anypoint**:
- Use the Jaggaer Connector (or HTTP Connector with Jaggaer REST APIs) to subscribe to supplier events.
- Add an HTTP Connector for `https://api.smartvmapi.com` with the `apikey` header.
- Build a flow: Jaggaer Supplier Event -> DataWeave Transform -> HTTP POST to Intelligent Data API -> DataWeave Transform -> Jaggaer Supplier Update.

**Boomi**:
- Use an HTTP Connection to the Jaggaer API as a listener.
- Create an HTTP Connection to `https://api.smartvmapi.com` with the `apikey` header.
- Build a process: Jaggaer Connector -> Map -> HTTP Connector -> Map -> Jaggaer Connector (update).

## Supplier Field Mapping

### Address Validation

| Jaggaer Field | API Field | Required |
|--------------|-----------|----------|
| `Supplier.Address.Line1` | `addressLine1` | Yes |
| `Supplier.Address.Line2` | `addressLine2` | No |
| `Supplier.Address.City` | `city` | Yes |
| `Supplier.Address.StateProvince` | `state` | No |
| `Supplier.Address.PostalCode` | `postalCode` | No |
| `Supplier.Address.CountryCode` | `country` | Yes |

### Tax ID Validation

| Jaggaer Field | API Field | Required |
|--------------|-----------|----------|
| `Supplier.TaxInformation.TaxID` | `taxId` | Yes |
| `Supplier.Address.CountryCode` | `country` | Yes |
| `Supplier.TaxInformation.TaxIDType` | `taxIdType` | No |

### Bank Account Validation

| Jaggaer Field | API Field | Required |
|--------------|-----------|----------|
| `Supplier.BankInformation.AccountNumber` | `accountNumber` | Yes |
| `Supplier.BankInformation.CountryCode` | `country` | Yes |
| `Supplier.BankInformation.RoutingNumber` | `routingNumber` | No |
| `Supplier.BankInformation.IBAN` | `iban` | No |
| `Supplier.BankInformation.SWIFTCode` | `bankCode` | No |

### Business Registration Lookup

| Jaggaer Field | API Field | Required |
|--------------|-----------|----------|
| `Supplier.CompanyName` | `companyName` | Yes |
| `Supplier.Address.CountryCode` | `country` | Yes |
| `Supplier.RegistrationNumber` | `registrationNumber` | No |
| `Supplier.Address.StateProvince` | `state` | No |

### Prohibited Party Screening

| Jaggaer Field | API Field | Required |
|--------------|-----------|----------|
| `Supplier.CompanyName` | `entityName` | Yes |
| `Supplier.EntityType` | `entityType` | No |
| `Supplier.Address.CountryCode` | `country` | No |

### Disqualified Directors Check

| Jaggaer Field | API Field | Required |
|--------------|-----------|----------|
| `Supplier.CompanyName` | `companyName` | Yes |
| `Supplier.Address.CountryCode` | `country` | Yes |
| `Supplier.RegistrationNumber` | `registrationNumber` | No |

## Workflow Trigger Configuration

### Onboarding

When a new supplier submits an onboarding form, the full validation suite runs:

1. Address Validation
2. Tax ID Validation
3. Bank Account Validation
4. Business Registration Lookup
5. Sanctions Screening (blocking -- supplier rejected if match found)
6. Disqualified Directors Check (blocking)

If any blocking validation fails, the supplier is routed to a review queue and the category manager is notified.

### Profile Update

When a supplier profile is updated, only changed fields trigger re-validation:

- Address changed -> re-validate address
- Tax ID changed -> re-validate tax ID
- Bank information changed -> re-validate bank account

### Periodic Review

Quarterly re-screening for sanctions and disqualified directors across the entire supplier base. Configure via **Administration > Scheduled Tasks** or the `periodicReview` trigger in `integration-config.json`.

## Custom Attributes Setup

Configure the following custom attributes on Jaggaer Supplier records to store enrichment results:

| Custom Attribute | Type | Description |
|------------------|------|-------------|
| `ID_AddressValidated` | Boolean | Whether the primary address passed validation |
| `ID_AddressConfidence` | Decimal | Address confidence score (0.0 - 1.0) |
| `ID_TaxIDVerified` | Boolean | Whether the tax ID was verified |
| `ID_BankValidated` | Boolean | Whether bank details were validated |
| `ID_SanctionsClear` | Boolean | Whether the supplier passed sanctions screening |
| `ID_DirectorsClear` | Boolean | Whether no disqualified directors were found |
| `ID_RegistrationNumber` | Text | Company registration number from lookup |
| `ID_LastValidationDate` | DateTime | Timestamp of the last validation run |

## Webhook Notification Setup

Configure webhooks to receive real-time notifications from the integration:

1. Navigate to **Administration > Integration Gateway > Webhooks**.
2. Register the callback endpoint for your environment.
3. Configure HMAC-SHA256 signature verification using a shared secret.
4. Subscribe to events:
   - `validation.completed` -- all validations finished for a supplier
   - `validation.failed` -- a validation request encountered an error
   - `sanctions.match_found` -- a sanctions match was detected (high priority, notifies compliance)

## Python Pipeline Example

For teams that prefer a scripted approach using the Jaggaer REST API.

```python
"""
Jaggaer -> Intelligent Data API enrichment pipeline.

Reads suppliers from Jaggaer via REST API, validates them against the
Intelligent Data API, and writes results back as custom attribute updates.

Prerequisites:
  - Jaggaer API credentials (OAuth2 client credentials)
  - Intelligent Data API key from portal.smartvmapi.com
"""

import requests
from typing import Any

# --- Configuration ---
JAGGAER_BASE_URL = "https://your-instance.jaggaer.com/api/v1"
JAGGAER_OAUTH_URL = "https://your-instance.jaggaer.com/oauth/token"
JAGGAER_CLIENT_ID = "your-jaggaer-client-id"
JAGGAER_CLIENT_SECRET = "your-jaggaer-client-secret"

INTELLIGENT_DATA_URL = "https://api.smartvmapi.com"
INTELLIGENT_DATA_API_KEY = "svm..."


def get_jaggaer_token() -> str:
    """Obtain an OAuth2 access token for Jaggaer REST API."""
    resp = requests.post(
        JAGGAER_OAUTH_URL,
        data={
            "grant_type": "client_credentials",
            "client_id": JAGGAER_CLIENT_ID,
            "client_secret": JAGGAER_CLIENT_SECRET,
        },
        timeout=30,
    )
    resp.raise_for_status()
    return resp.json()["access_token"]


def get_suppliers(token: str, limit: int = 50) -> list[dict[str, Any]]:
    """Fetch suppliers from Jaggaer Supplier Management API."""
    headers = {
        "Authorization": f"Bearer {token}",
        "Accept": "application/json",
    }
    resp = requests.get(
        f"{JAGGAER_BASE_URL}/suppliers",
        headers=headers,
        params={"status": "active", "limit": limit},
        timeout=30,
    )
    resp.raise_for_status()
    return resp.json().get("suppliers", [])


def validate_address(supplier: dict[str, Any]) -> dict[str, Any]:
    """Validate supplier address via Intelligent Data API."""
    address = supplier.get("address", {})
    payload = {
        "addressLine1": address.get("line1", ""),
        "city": address.get("city", ""),
        "country": address.get("countryCode", ""),
    }
    if address.get("line2"):
        payload["addressLine2"] = address["line2"]
    if address.get("stateProvince"):
        payload["state"] = address["stateProvince"]
    if address.get("postalCode"):
        payload["postalCode"] = address["postalCode"]

    resp = requests.post(
        f"{INTELLIGENT_DATA_URL}/api/address/validate",
        headers={"apikey": INTELLIGENT_DATA_API_KEY, "Content-Type": "application/json"},
        json=payload,
        timeout=30,
    )
    resp.raise_for_status()
    return resp.json()


def validate_tax_id(supplier: dict[str, Any]) -> dict[str, Any]:
    """Validate supplier tax ID via Intelligent Data API."""
    tax_info = supplier.get("taxInformation", {})
    payload = {
        "taxId": tax_info.get("taxId", ""),
        "country": supplier.get("address", {}).get("countryCode", ""),
    }
    if tax_info.get("taxIdType"):
        payload["taxIdType"] = tax_info["taxIdType"]

    resp = requests.post(
        f"{INTELLIGENT_DATA_URL}/api/tax/validate",
        headers={"apikey": INTELLIGENT_DATA_API_KEY, "Content-Type": "application/json"},
        json=payload,
        timeout=30,
    )
    resp.raise_for_status()
    return resp.json()


def validate_bank(supplier: dict[str, Any]) -> dict[str, Any]:
    """Validate supplier bank details via Intelligent Data API."""
    bank_info = supplier.get("bankInformation", {})
    payload = {
        "accountNumber": bank_info.get("accountNumber", ""),
        "country": bank_info.get("countryCode", ""),
    }
    if bank_info.get("routingNumber"):
        payload["routingNumber"] = bank_info["routingNumber"]
    if bank_info.get("iban"):
        payload["iban"] = bank_info["iban"]
    if bank_info.get("swiftCode"):
        payload["bankCode"] = bank_info["swiftCode"]

    resp = requests.post(
        f"{INTELLIGENT_DATA_URL}/api/bank/validate",
        headers={"apikey": INTELLIGENT_DATA_API_KEY, "Content-Type": "application/json"},
        json=payload,
        timeout=30,
    )
    resp.raise_for_status()
    return resp.json()


def screen_sanctions(supplier: dict[str, Any]) -> dict[str, Any]:
    """Screen supplier against sanctions lists."""
    payload = {"entityName": supplier.get("companyName", "")}
    country = supplier.get("address", {}).get("countryCode")
    if country:
        payload["country"] = country

    resp = requests.post(
        f"{INTELLIGENT_DATA_URL}/api/prohibited/lookup",
        headers={"apikey": INTELLIGENT_DATA_API_KEY, "Content-Type": "application/json"},
        json=payload,
        timeout=30,
    )
    resp.raise_for_status()
    return resp.json()


def check_directors(supplier: dict[str, Any]) -> dict[str, Any]:
    """Check for disqualified directors."""
    payload = {
        "companyName": supplier.get("companyName", ""),
        "country": supplier.get("address", {}).get("countryCode", ""),
    }
    if supplier.get("registrationNumber"):
        payload["registrationNumber"] = supplier["registrationNumber"]

    resp = requests.post(
        f"{INTELLIGENT_DATA_URL}/api/disqualifieddirectors/validate",
        headers={"apikey": INTELLIGENT_DATA_API_KEY, "Content-Type": "application/json"},
        json=payload,
        timeout=30,
    )
    resp.raise_for_status()
    return resp.json()


def update_supplier(token: str, supplier_id: str, custom_attrs: dict[str, Any]) -> None:
    """Write enrichment results back to Jaggaer supplier custom attributes."""
    headers = {
        "Authorization": f"Bearer {token}",
        "Content-Type": "application/json",
    }
    payload = {"customAttributes": custom_attrs}
    resp = requests.patch(
        f"{JAGGAER_BASE_URL}/suppliers/{supplier_id}",
        headers=headers,
        json=payload,
        timeout=30,
    )
    resp.raise_for_status()


def enrich_suppliers() -> None:
    """Main pipeline: fetch suppliers, validate, and write back results."""
    token = get_jaggaer_token()
    suppliers = get_suppliers(token)
    print(f"Processing {len(suppliers)} suppliers...")

    for supplier in suppliers:
        supplier_id = supplier.get("id", "")
        supplier_name = supplier.get("companyName", "Unknown")
        results: dict[str, Any] = {}

        # Address validation
        try:
            addr_result = validate_address(supplier)
            results["ID_AddressValidated"] = addr_result.get("is_valid", False)
            results["ID_AddressConfidence"] = addr_result.get("confidence_score", 0.0)
        except requests.RequestException as e:
            print(f"  Address validation failed for {supplier_name}: {e}")

        # Tax ID validation
        tax_info = supplier.get("taxInformation", {})
        if tax_info.get("taxId"):
            try:
                tax_result = validate_tax_id(supplier)
                results["ID_TaxIDVerified"] = tax_result.get("is_valid", False)
            except requests.RequestException as e:
                print(f"  Tax ID validation failed for {supplier_name}: {e}")

        # Bank account validation
        bank_info = supplier.get("bankInformation", {})
        if bank_info.get("accountNumber"):
            try:
                bank_result = validate_bank(supplier)
                results["ID_BankValidated"] = bank_result.get("is_valid", False)
            except requests.RequestException as e:
                print(f"  Bank validation failed for {supplier_name}: {e}")

        # Sanctions screening
        try:
            sanctions_result = screen_sanctions(supplier)
            results["ID_SanctionsClear"] = sanctions_result.get("matches_found", 1) == 0
        except requests.RequestException as e:
            print(f"  Sanctions screening failed for {supplier_name}: {e}")

        # Disqualified directors check
        try:
            directors_result = check_directors(supplier)
            results["ID_DirectorsClear"] = directors_result.get("matches_found", 1) == 0
        except requests.RequestException as e:
            print(f"  Directors check failed for {supplier_name}: {e}")

        # Write results back to Jaggaer
        if results:
            try:
                update_supplier(token, supplier_id, results)
                print(f"  Updated supplier {supplier_name} (ID: {supplier_id})")
            except requests.RequestException as e:
                print(f"  Failed to update {supplier_name}: {e}")


if __name__ == "__main__":
    enrich_suppliers()
```

## API Endpoints Reference

| Endpoint | Description |
|----------|-------------|
| `POST /api/address/validate` | Validate and standardize a postal address |
| `POST /api/tax/validate` | Validate a tax identification number |
| `POST /api/bank/validate` | Verify bank account details |
| `POST /api/businessregistration/lookup` | Look up official business registration data |
| `POST /api/prohibited/lookup` | Screen against global sanctions lists |
| `POST /api/disqualifieddirectors/validate` | Check for disqualified directors |

## Support

- **Portal**: [portal.smartvmapi.com](https://portal.smartvmapi.com)
- **API Documentation**: [portal.smartvmapi.com/docs](https://portal.smartvmapi.com/docs)
- **Jaggaer Support**: Contact your Jaggaer account team for Integration Gateway configuration assistance
