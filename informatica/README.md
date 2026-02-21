# Intelligent Data API -- Informatica IICS Integration

Informatica Intelligent Cloud Services (IICS) REST V2 connector configuration for the **Intelligent Data API** by apexanalytix.

**Base URL:** `https://api.smartvmapi.com`
**Authentication:** API key passed via the `apikey` HTTP header

## Getting an API Key

1. Sign up at [portal.smartvmapi.com](https://portal.smartvmapi.com).
2. Navigate to **API Keys** in the dashboard.
3. Click **Generate Key** and copy the key value.
4. Store the key securely -- you will need it during connection setup.

## Available Operations

| Operation | Endpoint | Required Fields |
|---|---|---|
| Address Validation | `POST /api/address/validate` | addressLine1, city, country |
| Tax ID Validation | `POST /api/tax/validate` | taxId, country |
| Bank Account Validation | `POST /api/bank/validate` | accountNumber, country |
| Business Registration Lookup | `POST /api/businessregistration/lookup` | companyName, country |
| Prohibited Party Screening | `POST /api/prohibited/lookup` | entityName |
| Disqualified Directors Validation | `POST /api/disqualifieddirectors/validate` | companyName, country |

## Setup

### Prerequisites

- Informatica Intelligent Cloud Services (IICS) account
- Secure Agent installed and registered (for on-premise sources)
- A valid Intelligent Data API key

### 1. Create the REST V2 Connection

1. Log in to IICS and navigate to **Administrator > Connections**.
2. Click **New Connection** and select **REST V2** as the connector type.
3. Configure the connection properties:

| Property | Value |
|---|---|
| Connection Name | `SmartVM_API_Connection` |
| Base URL | `https://api.smartvmapi.com` |
| Authentication Type | Custom |
| Custom Auth Header Name | `apikey` |
| Custom Auth Header Value | *(your API key)* |

4. Under **Advanced Settings**:
   - Set **Connection Timeout** to `30` seconds.
   - Set **Read Timeout** to `60` seconds.
   - Keep **Validate SSL Certificate** enabled.
5. Click **Test Connection** to verify connectivity.
6. Click **Save**.

### 2. Create a Mapping with REST V2 Transformation

For each API operation, create a mapping that uses a REST V2 transformation:

1. Go to **Data Integration > New > Mapping**.
2. Add a **Source** transformation for your input data (database table, flat file, etc.).
3. Add a **REST V2** transformation and configure it:
   - **Connection:** `SmartVM_API_Connection`
   - **Resource:** Select or enter the resource path (e.g., `/api/address/validate`)
   - **HTTP Method:** `POST`
   - **Request Content Type:** `application/json`
   - **Response Content Type:** `application/json`
4. Map source fields to the REST V2 request fields using the field mappings from `connection-config.json`.
5. Add a **Target** transformation to write the API response to your destination.
6. Save and validate the mapping.

### 3. Configure Request Field Mappings

Use the `mappingTemplates` section in `connection-config.json` as a reference. For example, for Address Validation:

| Source Field | Target Field | Transformation |
|---|---|---|
| ADDR_LINE_1 | addressLine1 | TRIM |
| ADDR_LINE_2 | addressLine2 | TRIM |
| CITY_NAME | city | TRIM |
| STATE_CODE | state | UPPER |
| POSTAL_CODE | postalCode | TRIM |
| COUNTRY_CODE | country | UPPER |

### 4. Create a Taskflow for Orchestration

To run multiple operations in sequence or parallel:

1. Go to **Data Integration > New > Taskflow**.
2. Add your mappings as tasks within the taskflow.
3. Configure task dependencies:

```
[Start]
   |
   +--> [Address Validation Mapping]
   |         |
   |         v
   +--> [Tax ID Validation Mapping]
   |         |
   |         v
   +--> [Bank Account Validation Mapping]
   |
   +--> [Prohibited Party Screening Mapping]
   |
   v
[End]
```

4. Add **Error Handling** paths for each task:
   - On failure: send email notification or write to error log.
   - On success: proceed to the next task.
5. Save and run the taskflow.

### 5. Example: Address Validation Mapping

Here is a step-by-step walkthrough for a complete Address Validation mapping:

**Source:** Database table `VENDOR_ADDRESSES`

**Mapping:**

1. **Source** transformation reads from `VENDOR_ADDRESSES`.
2. **Expression** transformation (optional) applies any pre-processing:
   - Trim whitespace from all string fields.
   - Convert country codes to ISO 3166-1 alpha-2 format.
3. **REST V2** transformation sends the request to `/api/address/validate`:
   - Input ports: `addressLine1`, `addressLine2`, `city`, `state`, `postalCode`, `country`
   - Output ports: `isValid`, `standardizedAddress`, `confidence`, `messages`
4. **Router** transformation (optional) splits valid and invalid results.
5. **Target** transformation writes results to `VENDOR_ADDRESSES_VALIDATED`.

### 6. Parameterization

Use IICS parameter files to manage environment-specific values:

```
$SmartVM_BaseUrl=https://api.smartvmapi.com
$SmartVM_ApiKey=your-api-key-here
$SmartVM_Timeout=60
```

Reference these parameters in your connection and mapping configurations for easy promotion across development, QA, and production environments.

## Error Handling

Common HTTP status codes and recommended handling:

| Status | Meaning | Action |
|---|---|---|
| 200 | Success | Process the response normally |
| 400 | Bad Request | Check required fields; log and skip the record |
| 401 | Unauthorized | API key is invalid or expired; check connection settings |
| 429 | Rate Limited | Pause and retry after the `Retry-After` interval |
| 500 | Server Error | Retry up to 3 times with exponential backoff |

In IICS, configure error handling at the mapping level:

1. Set **On Error** to **Continue** for non-critical validations.
2. Use an **Error** output group on the REST V2 transformation to capture failed records.
3. Route failed records to a separate error target for review.

## Batch Processing Tips

- Use **Session Properties** to control batch size (recommended: 50-100 records per REST call).
- Enable **High Throughput** mode on the Secure Agent for large datasets.
- Monitor job progress in **Monitor > Running Jobs**.

## Support

- **Documentation:** [portal.smartvmapi.com/docs](https://portal.smartvmapi.com/docs)
- **API Status:** [status.smartvmapi.com](https://status.smartvmapi.com)
