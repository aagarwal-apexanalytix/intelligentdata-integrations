# Intelligent Data API -- Dell Boomi Integration

Dell Boomi process components for the **Intelligent Data API** by apexanalytix.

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

- Dell Boomi AtomSphere account
- A Boomi Atom or Molecule runtime (local or cloud)
- A valid Intelligent Data API key

### 1. Create the HTTP Connection

1. In Boomi AtomSphere, go to **Build > Connections**.
2. Click **New** and select **HTTP Client** connector.
3. Configure the connection:
   - **URL:** `https://api.smartvmapi.com`
   - **Authentication Type:** None (we use a custom header instead)
4. Under **Connection Settings**, add a custom HTTP header:
   - **Header Name:** `apikey`
   - **Header Value:** Your API key
5. Enable SSL and leave **Trust All Certificates** unchecked.
6. Set **Connection Timeout** to `30000` ms and **Read Timeout** to `60000` ms.
7. Save the connection.

### 2. Configure Operations

For each API endpoint, create an HTTP Client operation:

1. Go to **Build > Operations** and click **New**.
2. Select **HTTP Client** as the connector type.
3. Configure each operation:

**Address Validation:**
- HTTP Method: `POST`
- Resource Path: `/api/address/validate`
- Content Type: `application/json`
- Response Content Type: `application/json`

**Tax ID Validation:**
- HTTP Method: `POST`
- Resource Path: `/api/tax/validate`
- Content Type: `application/json`
- Response Content Type: `application/json`

**Bank Account Validation:**
- HTTP Method: `POST`
- Resource Path: `/api/bank/validate`
- Content Type: `application/json`
- Response Content Type: `application/json`

**Business Registration Lookup:**
- HTTP Method: `POST`
- Resource Path: `/api/businessregistration/lookup`
- Content Type: `application/json`
- Response Content Type: `application/json`

**Prohibited Party Screening:**
- HTTP Method: `POST`
- Resource Path: `/api/prohibited/lookup`
- Content Type: `application/json`
- Response Content Type: `application/json`

**Disqualified Directors Validation:**
- HTTP Method: `POST`
- Resource Path: `/api/disqualifieddirectors/validate`
- Content Type: `application/json`
- Response Content Type: `application/json`

### 3. Import JSON Profiles

1. Go to **Build > Profiles** and click **New > JSON**.
2. Use the `requestProfile` and `responseProfile` definitions from `process-config.json` as a reference.
3. Create a JSON profile for each request and response pair (12 profiles total).
4. You can also import from sample JSON payloads if available.

### 4. Build a Process

A typical Boomi process for the Intelligent Data API follows this pattern:

```
[Start Shape] --> [Map: Source to Request] --> [HTTP Connector] --> [Map: Response to Target] --> [End Shape]
```

**Step-by-step:**

1. Create a new process in **Build > Process**.
2. Add a **Start** shape with your source connector (database, flat file, etc.).
3. Add a **Map** shape to transform source data into the API request format.
   - Source profile: your source data profile.
   - Destination profile: the appropriate request JSON profile.
4. Add an **HTTP Client** connector shape.
   - Connection: SmartVM API Connection.
   - Operation: the appropriate operation (e.g., Address Validation).
5. Add a second **Map** shape to transform the API response.
   - Source profile: the response JSON profile.
   - Destination profile: your target data profile.
6. Add an **End** shape or route to the next step.

### 5. Multi-Operation Process with Decision Shape

To route to different operations based on incoming data:

1. Add a **Decision** shape after the Start shape.
2. Set the decision property to a field like `operationType`.
3. Create branches for each operation value:
   - `addressValidation` -> Address Validation connector
   - `taxValidation` -> Tax ID Validation connector
   - `bankValidation` -> Bank Account Validation connector
   - `businessRegistrationLookup` -> Business Registration Lookup connector
   - `prohibitedScreening` -> Prohibited Party Screening connector
   - `disqualifiedDirectorsValidation` -> Disqualified Directors Validation connector

### 6. Deploy to Atom/Molecule

1. Go to **Deploy > Deployments**.
2. Select your process and the target Atom or Molecule environment.
3. Click **Deploy**.
4. Verify the deployment in **Manage > Atom Management**.

## Error Handling

Add **Try/Catch** shapes around the HTTP connector to handle errors:

- **HTTP 400 (Bad Request):** Missing or invalid required fields. Check your Map configuration.
- **HTTP 401 (Unauthorized):** API key is missing or invalid. Verify the `apikey` header.
- **HTTP 429 (Too Many Requests):** Rate limit exceeded. Add a retry with exponential backoff.
- **HTTP 5xx (Server Error):** Transient error. Configure automatic retries (max 3, 1-second delay).

## Batch Processing

For high-volume scenarios:

1. Use a **Flow Control** shape to split large datasets into batches.
2. Set batch size to 50-100 records per batch.
3. Use **Process Properties** to track batch progress.
4. Add a **Notify** shape for batch completion alerts.

## Support

- **Documentation:** [portal.smartvmapi.com/docs](https://portal.smartvmapi.com/docs)
- **API Status:** [status.smartvmapi.com](https://status.smartvmapi.com)
