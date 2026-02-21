# Intelligent Data API -- Coupa Integration

Integrate the [Intelligent Data API](https://portal.smartvmapi.com) by apexanalytix with Coupa Supplier Management for automated supplier data validation and enrichment. Validate addresses, tax IDs, bank accounts, business registrations, sanctions screening, and disqualified directors directly within Coupa procurement workflows.

## Getting an API Key

1. Visit [portal.smartvmapi.com](https://portal.smartvmapi.com) and create an account.
2. Choose a subscription plan (Free tier includes 100 API calls/month).
3. Navigate to **API Keys** in the portal dashboard.
4. Copy your API key (starts with `svm`). Keep it confidential.

## Architecture Overview

```
Coupa BSM                  Middleware (optional)         Intelligent Data API
+-----------------+        +--------------------+        +------------------------+
| Supplier Create |------->| MuleSoft / Boomi / |------->| POST /api/address/     |
| Supplier Update |        | CIP Flow           |        |      validate          |
| SIR Submit      |------->|                    |------->| POST /api/tax/validate |
|                 |        | Transform & Route  |------->| POST /api/bank/        |
|                 |<-------| Write-back results |<-------|      validate          |
+-----------------+        +--------------------+        +------------------------+
```

## Setup

### Option 1: Coupa External Data Source (Direct)

1. **Go to** Setup > Integration > External Data Sources in Coupa admin.
2. **Create a new External Data Source**:
   - **Name**: `Intelligent Data API`
   - **URL**: `https://api.smartvmapi.com`
   - **Authentication**: Custom Header
   - **Header Name**: `apikey`
   - **Header Value**: your API key (`svm...`)
3. **Create Data Enrichment mappings** for each validation type you need (see `integration-config.json` for field mapping details).

### Option 2: Coupa Integration Platform (CIP)

1. Navigate to **Platform > Integration Studio** in Coupa.
2. Import the flow template from `integration-config.json` or create a new integration:
   - **Trigger**: Supplier object create/update events.
   - **Steps**: Extract supplier data, call Intelligent Data API, write back results.
3. Configure the HTTP connection:
   - **Base URL**: `https://api.smartvmapi.com`
   - **Custom Headers**: `apikey: <your-api-key>`
4. Map supplier fields to API request fields using the mappings in `integration-config.json`.
5. Activate the flow.

### Option 3: Middleware (MuleSoft / Boomi)

For complex transformation or multi-system orchestration, route through middleware.

**MuleSoft Anypoint**:
- Create an HTTP Connector for `https://api.smartvmapi.com`
- Add a property for the `apikey` header
- Build a flow: Coupa Connector (supplier trigger) -> DataWeave transform -> HTTP Request -> DataWeave transform -> Coupa Connector (supplier update)

**Boomi**:
- Create an HTTP Connection to `https://api.smartvmapi.com`
- Add the `apikey` header in the HTTP Operation
- Build a process: Coupa Connector (Start) -> Map -> HTTP Connector -> Map -> Coupa Connector (Update)

## Supplier Field Mapping

### Address Validation

| Coupa Field | API Field | Required |
|------------|-----------|----------|
| `supplier.street1` | `addressLine1` | Yes |
| `supplier.street2` | `addressLine2` | No |
| `supplier.city` | `city` | Yes |
| `supplier.state` | `state` | No |
| `supplier.postal_code` | `postalCode` | No |
| `supplier.country.code` | `country` | Yes |

### Tax ID Validation

| Coupa Field | API Field | Required |
|------------|-----------|----------|
| `supplier.tax_id` | `taxId` | Yes |
| `supplier.country.code` | `country` | Yes |
| `custom_fields.tax_id_type` | `taxIdType` | No |

### Bank Account Validation

| Coupa Field | API Field | Required |
|------------|-----------|----------|
| `remit_to_addresses[0].bank_account.account_number` | `accountNumber` | Yes |
| `remit_to_addresses[0].bank_account.country.code` | `country` | Yes |
| `remit_to_addresses[0].bank_account.routing_number` | `routingNumber` | No |
| `remit_to_addresses[0].bank_account.iban` | `iban` | No |
| `remit_to_addresses[0].bank_account.swift_code` | `bankCode` | No |

### Business Registration Lookup

| Coupa Field | API Field | Required |
|------------|-----------|----------|
| `supplier.name` | `companyName` | Yes |
| `supplier.country.code` | `country` | Yes |
| `custom_fields.registration_number` | `registrationNumber` | No |
| `supplier.state` | `state` | No |

### Prohibited Party Screening

| Coupa Field | API Field | Required |
|------------|-----------|----------|
| `supplier.name` | `entityName` | Yes |
| `supplier.supplier_type` | `entityType` | No |
| `supplier.country.code` | `country` | No |

### Disqualified Directors Check

| Coupa Field | API Field | Required |
|------------|-----------|----------|
| `supplier.name` | `companyName` | Yes |
| `supplier.country.code` | `country` | Yes |
| `custom_fields.registration_number` | `registrationNumber` | No |

## Custom Fields Setup

Create the following custom fields on the Coupa Supplier object to store enrichment results:

| Custom Field Name | Type | Description |
|-------------------|------|-------------|
| `address_validated` | Boolean | Whether the primary address passed validation |
| `address_confidence` | Decimal | Address confidence score (0.0 - 1.0) |
| `tax_id_verified` | Boolean | Whether the tax ID was verified |
| `bank_validated` | Boolean | Whether bank details were validated |
| `sanctions_clear` | Boolean | Whether the supplier passed sanctions screening |
| `directors_clear` | Boolean | Whether no disqualified directors were found |
| `registration_number` | Text | Company registration number |
| `tax_id_type` | Text | Type of tax ID (EIN, VAT, TIN, etc.) |
| `last_enrichment_date` | Date/Time | Timestamp of the last enrichment run |

## Webhook / Callback Configuration

Configure a webhook in Coupa to receive asynchronous enrichment results:

1. Go to Setup > Integration > Webhooks.
2. Create a webhook for `Supplier` object updates.
3. The integration will fire callbacks on `enrichment.completed` and `enrichment.failed` events.

## Python Pipeline Example

For teams that prefer a scripted approach, use the Coupa REST API combined with the Intelligent Data API.

```python
"""
Coupa -> Intelligent Data API enrichment pipeline.

Reads suppliers from Coupa via REST API, validates them against the
Intelligent Data API, and writes results back as custom field updates.
"""

import requests
from typing import Any

# --- Configuration ---
COUPA_BASE_URL = "https://your-instance.coupahost.com/api"
COUPA_API_KEY = "your-coupa-api-key"
INTELLIGENT_DATA_URL = "https://api.smartvmapi.com"
INTELLIGENT_DATA_API_KEY = "svm..."

coupa_headers = {
    "Accept": "application/json",
    "Content-Type": "application/json",
    "X-COUPA-API-KEY": COUPA_API_KEY,
}

id_headers = {
    "Content-Type": "application/json",
    "Accept": "application/json",
    "apikey": INTELLIGENT_DATA_API_KEY,
}


def get_suppliers(status: str = "active", limit: int = 50) -> list[dict[str, Any]]:
    """Fetch suppliers from Coupa."""
    resp = requests.get(
        f"{COUPA_BASE_URL}/suppliers",
        headers=coupa_headers,
        params={"status": status, "limit": limit},
        timeout=30,
    )
    resp.raise_for_status()
    return resp.json()


def validate_address(supplier: dict[str, Any]) -> dict[str, Any]:
    """Validate supplier address via Intelligent Data API."""
    payload = {
        "addressLine1": supplier.get("street1", ""),
        "city": supplier.get("city", ""),
        "country": supplier.get("country", {}).get("code", ""),
    }
    if supplier.get("street2"):
        payload["addressLine2"] = supplier["street2"]
    if supplier.get("state"):
        payload["state"] = supplier["state"]
    if supplier.get("postal_code"):
        payload["postalCode"] = supplier["postal_code"]

    resp = requests.post(
        f"{INTELLIGENT_DATA_URL}/api/address/validate",
        headers=id_headers,
        json=payload,
        timeout=30,
    )
    resp.raise_for_status()
    return resp.json()


def validate_tax_id(supplier: dict[str, Any]) -> dict[str, Any]:
    """Validate supplier tax ID via Intelligent Data API."""
    payload = {
        "taxId": supplier.get("tax_id", ""),
        "country": supplier.get("country", {}).get("code", ""),
    }

    resp = requests.post(
        f"{INTELLIGENT_DATA_URL}/api/tax/validate",
        headers=id_headers,
        json=payload,
        timeout=30,
    )
    resp.raise_for_status()
    return resp.json()


def screen_sanctions(supplier: dict[str, Any]) -> dict[str, Any]:
    """Screen supplier against sanctions lists."""
    payload = {
        "entityName": supplier.get("name", ""),
    }
    if supplier.get("country"):
        payload["country"] = supplier["country"].get("code", "")

    resp = requests.post(
        f"{INTELLIGENT_DATA_URL}/api/prohibited/lookup",
        headers=id_headers,
        json=payload,
        timeout=30,
    )
    resp.raise_for_status()
    return resp.json()


def update_supplier(supplier_id: int, custom_fields: dict[str, Any]) -> None:
    """Write enrichment results back to Coupa supplier custom fields."""
    payload = {"custom_fields": custom_fields}
    resp = requests.put(
        f"{COUPA_BASE_URL}/suppliers/{supplier_id}",
        headers=coupa_headers,
        json=payload,
        timeout=30,
    )
    resp.raise_for_status()


def enrich_suppliers() -> None:
    """Main pipeline: fetch suppliers, validate, and write back results."""
    suppliers = get_suppliers()
    print(f"Processing {len(suppliers)} suppliers...")

    for supplier in suppliers:
        supplier_id = supplier["id"]
        supplier_name = supplier.get("name", "Unknown")
        results: dict[str, Any] = {}

        # Address validation
        try:
            addr_result = validate_address(supplier)
            results["address_validated"] = addr_result.get("is_valid", False)
            results["address_confidence"] = addr_result.get("confidence_score", 0.0)
        except requests.RequestException as e:
            print(f"  Address validation failed for {supplier_name}: {e}")

        # Tax ID validation
        if supplier.get("tax_id"):
            try:
                tax_result = validate_tax_id(supplier)
                results["tax_id_verified"] = tax_result.get("is_valid", False)
            except requests.RequestException as e:
                print(f"  Tax ID validation failed for {supplier_name}: {e}")

        # Sanctions screening
        try:
            sanctions_result = screen_sanctions(supplier)
            results["sanctions_clear"] = sanctions_result.get("matches_found", 1) == 0
        except requests.RequestException as e:
            print(f"  Sanctions screening failed for {supplier_name}: {e}")

        # Write results back to Coupa
        if results:
            try:
                update_supplier(supplier_id, results)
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
- **Coupa Community**: Search for "apexanalytix" in the Coupa Community marketplace
