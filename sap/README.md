# Intelligent Data API -- SAP SDK

ABAP and SAP BTP integration for the **apexanalytix Intelligent Data API**,
providing vendor validation and compliance checks from SAP S/4HANA, ECC, or
BTP applications.

## Getting an API Key

1. Sign up at **<https://portal.smartvmapi.com>**.
2. Navigate to **API Keys** and generate a new key.
3. Copy the key -- you will need it when configuring the destination.

## Setup Options

### Option A: SAP BTP Destination (Cloud)

Import `btp-destination.json` into your BTP subaccount or create the
destination manually:

1. Open **SAP BTP Cockpit > Connectivity > Destinations**.
2. Click **Import Destination** and select `btp-destination.json`.
3. Replace `YOUR_API_KEY` with your actual API key.
4. Save the destination.

| Property | Value |
|---|---|
| Name | `IntelligentData` |
| URL | `https://api.smartvmapi.com` |
| Authentication | `NoAuthentication` |
| Proxy Type | `Internet` |
| Type | `HTTP` |

The API key is passed as a custom header `apikey` via the
`URL.headers.apikey` additional property.

### Option B: ABAP RFC Destination (On-Premise S/4HANA / ECC)

1. Open transaction **SM59**.
2. Create a new destination of type **G** (HTTP connection to external server).

| Field | Value |
|---|---|
| RFC Destination | `IntelligentData` |
| Host | `api.smartvmapi.com` |
| Port | `443` |
| Path Prefix | *(leave blank)* |
| SSL | Active, SSL Client `DEFAULT` or `ANONYM` |

3. On the **Logon & Security** tab, set SSL to **Active**.
4. Import the TLS certificate via **STRUST** (transaction) if your system
   does not already trust the public CA chain.

Deploy `ZCL_INTELLIGENTDATA.abap` via **SE24** or **ADT** (ABAP Development Tools).

### Option C: SAP CPI / Integration Suite iFlow

Create a REST adapter channel pointing to the BTP destination:

```
Sender: your system
  |
  v
[Content Modifier]          -- Set header "apikey" from externalized parameter
  |
  v
[Request-Reply]
  +-- HTTP Adapter
        Address: /api/address/validate   (or other endpoint)
        Method:  POST
        Destination: IntelligentData
  |
  v
[Content Modifier]          -- Map response to target format
  |
  v
Receiver: your system
```

**iFlow externalized parameters:**

| Parameter | Description |
|---|---|
| `apikey` | Your Intelligent Data API key |
| `endpoint_path` | API path, e.g. `/api/address/validate` |

In the Content Modifier before the HTTP adapter, add a header:

| Action | Name | Source Type | Source Value |
|---|---|---|---|
| Create | `apikey` | External Parameter | `{{apikey}}` |
| Create | `Content-Type` | Constant | `application/json` |

## ABAP Usage Examples

### Validate an Address

```abap
DATA(lo_api) = NEW zcl_intelligentdata( iv_apikey = 'your-api-key' ).

TRY.
    DATA(lv_result) = lo_api->validate_address(
      iv_address_line1 = '123 Main St'
      iv_city          = 'Springfield'
      iv_state         = 'IL'
      iv_postal_code   = '62701'
      iv_country       = 'US'
    ).
    WRITE: / lv_result.
  CATCH cx_root INTO DATA(lx_err).
    WRITE: / 'Error:', lx_err->get_text( ).
ENDTRY.
```

### Validate a Tax ID

```abap
DATA(lv_result) = lo_api->validate_tax_id(
  iv_tax_id      = '12-3456789'
  iv_country     = 'US'
  iv_tax_id_type = 'EIN'
).
```

### Validate a Bank Account

```abap
DATA(lv_result) = lo_api->validate_bank_account(
  iv_account_number = '1234567890'
  iv_country        = 'US'
  iv_routing_number = '021000021'
).
```

### Look Up a Business Registration

```abap
DATA(lv_result) = lo_api->lookup_business(
  iv_company_name = 'Acme Corporation'
  iv_country      = 'US'
  iv_state        = 'DE'
).
```

### Screen for Prohibited Parties (Sanctions)

```abap
DATA(lv_result) = lo_api->check_sanctions(
  iv_entity_name = 'John Doe'
  iv_entity_type = 'individual'
).
```

### Check Disqualified Directors

```abap
DATA(lv_result) = lo_api->check_directors(
  iv_company_name        = 'Acme Corporation'
  iv_country             = 'GB'
  iv_registration_number = '12345678'
).
```

## Parsing JSON Responses

Use `/ui2/cl_json` to deserialize into an ABAP structure:

```abap
TYPES:
  BEGIN OF ty_address_result,
    isvalid       TYPE abap_bool,
    addressline1  TYPE string,
    city          TYPE string,
    state         TYPE string,
    postalcode    TYPE string,
    country       TYPE string,
  END OF ty_address_result.

DATA ls_result TYPE ty_address_result.

/ui2/cl_json=>deserialize(
  EXPORTING json = lv_result
  CHANGING  data = ls_result ).

IF ls_result-isvalid = abap_true.
  WRITE: / 'Address is valid'.
ENDIF.
```

## Error Handling

All methods raise `cx_root` exceptions on failure. Common causes:

| Symptom | Resolution |
|---|---|
| `ICM_HTTP_SSL_PEER_CERT_UNTRUSTED` | Import the CA certificate via STRUST |
| HTTP 401 | Verify your API key is correct |
| HTTP 429 | You have exceeded your rate limit; wait or upgrade your plan |
| Connection timeout | Check SM59 destination, proxy settings, firewall rules |

## License

Copyright apexanalytix. All rights reserved.
