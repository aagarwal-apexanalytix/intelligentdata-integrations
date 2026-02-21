# Intelligent Data API -- SAP Ariba Integration

Integrate the [Intelligent Data API](https://portal.smartvmapi.com) by apexanalytix with SAP Ariba for automated supplier data validation and enrichment. Validate addresses, tax IDs, bank accounts, business registrations, sanctions screening, and disqualified directors within Ariba supplier lifecycle workflows.

## Getting an API Key

1. Visit [portal.smartvmapi.com](https://portal.smartvmapi.com) and create an account.
2. Choose a subscription plan (Free tier includes 100 API calls/month).
3. Navigate to **API Keys** in the portal dashboard.
4. Copy your API key (starts with `svm`). Keep it confidential.

## Architecture Overview

```
SAP Ariba                   SAP Integration Suite / CIG       Intelligent Data API
+-------------------+       +----------------------------+    +------------------------+
| Supplier Onboard  |------>| Cloud Integration Gateway  |--->| POST /api/address/     |
| Supplier Update   |       | or SAP BTP Integration     |    |      validate          |
| Qualification     |------>| Suite iFlow                |--->| POST /api/tax/validate |
|                   |       |                            |--->| POST /api/bank/        |
|                   |<------| Transform & write-back     |<---|      validate          |
+-------------------+       +----------------------------+    +------------------------+
```

## Setup

### Option 1: SAP Ariba Integration Toolkit

1. **Log in** to SAP Ariba as an administrator.
2. Navigate to **Manage > Integration Toolkit > Custom Data Enrichment**.
3. **Create a new enrichment endpoint**:
   - **Name**: `Intelligent Data API`
   - **Endpoint URL**: `https://api.smartvmapi.com`
   - **Authentication**: Custom Header
   - **Header Name**: `apikey`
   - **Header Value**: your API key (`svm...`)
4. **Set up enrichment rules** to trigger on supplier lifecycle events (onboard, update, qualification submit).
5. **Map fields** from Ariba Vendor objects to API request fields (see Field Mapping section below).
6. **Test** the connection using the Ariba Integration Toolkit test utility.

### Option 2: Cloud Integration Gateway (CIG) with SAP Integration Suite

For organizations using SAP BTP and SAP Integration Suite:

1. **Open** SAP Integration Suite on your BTP subaccount.
2. **Create** or import the iFlow template `SupplierDataEnrichment_IntelligentData`:
   - **Sender**: Ariba adapter subscribed to Supplier Lifecycle Events.
   - **Receiver**: HTTP adapter pointing to `https://api.smartvmapi.com`.
3. **Configure** the HTTP receiver channel:
   - **Address**: `https://api.smartvmapi.com`
   - **Proxy Type**: Internet
   - **Authentication**: None (API key is passed as a custom header)
   - **Request Header**: `apikey: <your-api-key>`
4. **Create message mappings** to transform Ariba Vendor XML/JSON to Intelligent Data API request format.
5. **Deploy** and activate the iFlow.

### Option 3: SAP Cloud Platform Integration (CPI) Direct

For standalone CPI without CIG:

1. Create an HTTP Connection in CPI to `https://api.smartvmapi.com`.
2. Add a Custom Header: `apikey: <your-api-key>`.
3. Build a process integration flow:
   - **Start**: Timer or Ariba webhook event.
   - **Content Modifier**: Set request headers.
   - **Request-Reply**: Call the Intelligent Data API endpoint.
   - **Mapping**: Transform response back to Ariba format.
   - **Receiver**: Ariba API to update supplier custom fields.

### Option 4: Middleware (MuleSoft / Boomi)

**MuleSoft Anypoint**:
- Use the SAP Ariba Connector to subscribe to supplier events.
- Add an HTTP Connector for `https://api.smartvmapi.com` with the `apikey` header.
- Build a flow: Ariba Supplier Event -> DataWeave Transform -> HTTP POST -> DataWeave Transform -> Ariba Supplier Update.

**Boomi**:
- Use the SAP Ariba Connector (Start shape) to listen for supplier events.
- Create an HTTP Connection to `https://api.smartvmapi.com`.
- Build a process: Ariba Connector -> Map -> HTTP Connector -> Map -> Ariba Connector (update).

## Supplier Field Mapping

### Address Validation

| Ariba Field | API Field | Required |
|------------|-----------|----------|
| `Vendor.PostalAddress.AddressLine1` | `addressLine1` | Yes |
| `Vendor.PostalAddress.AddressLine2` | `addressLine2` | No |
| `Vendor.PostalAddress.City` | `city` | Yes |
| `Vendor.PostalAddress.State` | `state` | No |
| `Vendor.PostalAddress.PostalCode` | `postalCode` | No |
| `Vendor.PostalAddress.Country.UniqueName` | `country` | Yes |

### Tax ID Validation

| Ariba Field | API Field | Required |
|------------|-----------|----------|
| `Vendor.TaxID` | `taxId` | Yes |
| `Vendor.PostalAddress.Country.UniqueName` | `country` | Yes |
| `Vendor.CustomFields.TaxIDType` | `taxIdType` | No |

### Bank Account Validation

| Ariba Field | API Field | Required |
|------------|-----------|----------|
| `Vendor.PaymentTerms.BankAccountNumber` | `accountNumber` | Yes |
| `Vendor.PaymentTerms.BankCountry.UniqueName` | `country` | Yes |
| `Vendor.PaymentTerms.BankRoutingNumber` | `routingNumber` | No |
| `Vendor.PaymentTerms.IBAN` | `iban` | No |
| `Vendor.PaymentTerms.SWIFTCode` | `bankCode` | No |

### Business Registration Lookup

| Ariba Field | API Field | Required |
|------------|-----------|----------|
| `Vendor.VendorName` | `companyName` | Yes |
| `Vendor.PostalAddress.Country.UniqueName` | `country` | Yes |
| `Vendor.CustomFields.RegistrationNumber` | `registrationNumber` | No |
| `Vendor.PostalAddress.State` | `state` | No |

### Prohibited Party Screening

| Ariba Field | API Field | Required |
|------------|-----------|----------|
| `Vendor.VendorName` | `entityName` | Yes |
| `Vendor.OrganizationType` | `entityType` | No |
| `Vendor.PostalAddress.Country.UniqueName` | `country` | No |

### Disqualified Directors Check

| Ariba Field | API Field | Required |
|------------|-----------|----------|
| `Vendor.VendorName` | `companyName` | Yes |
| `Vendor.PostalAddress.Country.UniqueName` | `country` | Yes |
| `Vendor.CustomFields.RegistrationNumber` | `registrationNumber` | No |

## Supplier Lifecycle Event Handlers

The integration supports two key lifecycle stages:

### Onboard

When a new supplier is registered or approved in Ariba, the full validation suite runs:

1. Address Validation (non-blocking)
2. Tax ID Validation (blocking -- supplier cannot proceed if invalid)
3. Bank Account Validation (optional, only if bank details provided)
4. Business Registration Lookup (non-blocking)
5. Sanctions Screening (blocking -- supplier rejected if match found)
6. Disqualified Directors Check (blocking)

### Update

When a supplier profile is updated, only changed fields are re-validated:

- Address changed -> re-validate address
- Tax ID changed -> re-validate tax ID
- Bank details changed -> re-validate bank account

## Custom Fields Setup

Configure the following custom fields on the Ariba Vendor object to store enrichment results:

| Custom Field Name | Type | Description |
|-------------------|------|-------------|
| `IntelligentData_AddressValid` | Boolean | Whether the primary address passed validation |
| `IntelligentData_AddressConfidence` | Decimal | Address confidence score (0.0 - 1.0) |
| `IntelligentData_TaxIDVerified` | Boolean | Whether the tax ID was verified |
| `IntelligentData_BankValidated` | Boolean | Whether bank details were validated |
| `IntelligentData_SanctionsClear` | Boolean | Whether the supplier passed sanctions screening |
| `IntelligentData_DirectorsClear` | Boolean | Whether no disqualified directors were found |
| `IntelligentData_RegistrationNumber` | Text | Company registration number from lookup |
| `IntelligentData_LastEnrichmentDate` | DateTime | Timestamp of the last enrichment run |

## Python Pipeline Example

For teams that prefer a scripted approach using Ariba Open APIs.

```python
"""
SAP Ariba -> Intelligent Data API enrichment pipeline.

Uses the Ariba Supplier Data API (Open APIs) to read suppliers,
validates them against the Intelligent Data API, and writes
enrichment results back via the Ariba Supplier Data API.

Prerequisites:
  - Ariba Open API application registered in SAP Ariba Developer Portal
  - OAuth2 client credentials for Ariba API access
  - Intelligent Data API key from portal.smartvmapi.com
"""

import requests
from typing import Any

# --- Configuration ---
ARIBA_BASE_URL = "https://openapi.ariba.com"
ARIBA_REALM = "your-realm"
ARIBA_API_KEY = "your-ariba-application-key"
ARIBA_OAUTH_URL = "https://api.ariba.com/v2/oauth/token"
ARIBA_CLIENT_ID = "your-ariba-client-id"
ARIBA_CLIENT_SECRET = "your-ariba-client-secret"

INTELLIGENT_DATA_URL = "https://api.smartvmapi.com"
INTELLIGENT_DATA_API_KEY = "svm..."


def get_ariba_token() -> str:
    """Obtain an OAuth2 access token for Ariba Open APIs."""
    resp = requests.post(
        ARIBA_OAUTH_URL,
        data={"grant_type": "client_credentials"},
        auth=(ARIBA_CLIENT_ID, ARIBA_CLIENT_SECRET),
        timeout=30,
    )
    resp.raise_for_status()
    return resp.json()["access_token"]


def get_suppliers(token: str, limit: int = 50) -> list[dict[str, Any]]:
    """Fetch suppliers from Ariba Supplier Data API."""
    headers = {
        "Authorization": f"Bearer {token}",
        "apikey": ARIBA_API_KEY,
        "Accept": "application/json",
    }
    resp = requests.get(
        f"{ARIBA_BASE_URL}/api/supplier-data-enrichment/v1/prod/vendors",
        headers=headers,
        params={"realm": ARIBA_REALM, "$top": limit},
        timeout=30,
    )
    resp.raise_for_status()
    return resp.json().get("value", [])


def validate_address(vendor: dict[str, Any]) -> dict[str, Any]:
    """Validate vendor address via Intelligent Data API."""
    address = vendor.get("PostalAddress", {})
    payload = {
        "addressLine1": address.get("AddressLine1", ""),
        "city": address.get("City", ""),
        "country": address.get("Country", {}).get("UniqueName", ""),
    }
    if address.get("AddressLine2"):
        payload["addressLine2"] = address["AddressLine2"]
    if address.get("State"):
        payload["state"] = address["State"]
    if address.get("PostalCode"):
        payload["postalCode"] = address["PostalCode"]

    resp = requests.post(
        f"{INTELLIGENT_DATA_URL}/api/address/validate",
        headers={"apikey": INTELLIGENT_DATA_API_KEY, "Content-Type": "application/json"},
        json=payload,
        timeout=30,
    )
    resp.raise_for_status()
    return resp.json()


def validate_tax_id(vendor: dict[str, Any]) -> dict[str, Any]:
    """Validate vendor tax ID via Intelligent Data API."""
    payload = {
        "taxId": vendor.get("TaxID", ""),
        "country": vendor.get("PostalAddress", {}).get("Country", {}).get("UniqueName", ""),
    }

    resp = requests.post(
        f"{INTELLIGENT_DATA_URL}/api/tax/validate",
        headers={"apikey": INTELLIGENT_DATA_API_KEY, "Content-Type": "application/json"},
        json=payload,
        timeout=30,
    )
    resp.raise_for_status()
    return resp.json()


def screen_sanctions(vendor: dict[str, Any]) -> dict[str, Any]:
    """Screen vendor against sanctions lists."""
    payload = {"entityName": vendor.get("VendorName", "")}
    country = vendor.get("PostalAddress", {}).get("Country", {}).get("UniqueName")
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


def update_vendor(token: str, vendor_id: str, custom_fields: dict[str, Any]) -> None:
    """Write enrichment results back to Ariba vendor custom fields."""
    headers = {
        "Authorization": f"Bearer {token}",
        "apikey": ARIBA_API_KEY,
        "Content-Type": "application/json",
    }
    payload = {"CustomFields": custom_fields}
    resp = requests.patch(
        f"{ARIBA_BASE_URL}/api/supplier-data-enrichment/v1/prod/vendors('{vendor_id}')",
        headers=headers,
        params={"realm": ARIBA_REALM},
        json=payload,
        timeout=30,
    )
    resp.raise_for_status()


def enrich_vendors() -> None:
    """Main pipeline: fetch vendors, validate, and write back results."""
    token = get_ariba_token()
    vendors = get_suppliers(token)
    print(f"Processing {len(vendors)} vendors...")

    for vendor in vendors:
        vendor_id = vendor.get("InternalId", "")
        vendor_name = vendor.get("VendorName", "Unknown")
        results: dict[str, Any] = {}

        # Address validation
        try:
            addr_result = validate_address(vendor)
            results["IntelligentData_AddressValid"] = addr_result.get("is_valid", False)
            results["IntelligentData_AddressConfidence"] = addr_result.get("confidence_score", 0.0)
        except requests.RequestException as e:
            print(f"  Address validation failed for {vendor_name}: {e}")

        # Tax ID validation
        if vendor.get("TaxID"):
            try:
                tax_result = validate_tax_id(vendor)
                results["IntelligentData_TaxIDVerified"] = tax_result.get("is_valid", False)
            except requests.RequestException as e:
                print(f"  Tax ID validation failed for {vendor_name}: {e}")

        # Sanctions screening
        try:
            sanctions_result = screen_sanctions(vendor)
            results["IntelligentData_SanctionsClear"] = (
                sanctions_result.get("matches_found", 1) == 0
            )
        except requests.RequestException as e:
            print(f"  Sanctions screening failed for {vendor_name}: {e}")

        # Write results back to Ariba
        if results:
            try:
                update_vendor(token, vendor_id, results)
                print(f"  Updated vendor {vendor_name} (ID: {vendor_id})")
            except requests.RequestException as e:
                print(f"  Failed to update {vendor_name}: {e}")


if __name__ == "__main__":
    enrich_vendors()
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
- **SAP Ariba Developer Portal**: Register your integration application for Open API access
