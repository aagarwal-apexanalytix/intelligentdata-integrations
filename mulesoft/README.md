# Intelligent Data API -- MuleSoft Connector

MuleSoft Mule 4 connector configuration for the **Intelligent Data API** by apexanalytix.

**Base URL:** `https://api.smartvmapi.com`
**Authentication:** API key passed via the `apikey` HTTP header

## Getting an API Key

1. Sign up at [portal.smartvmapi.com](https://portal.smartvmapi.com).
2. Navigate to **API Keys** in the dashboard.
3. Click **Generate Key** and copy the key value.
4. Store the key securely -- you will need it during connector setup.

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

- Anypoint Studio 7.x or later
- Mule Runtime 4.4+ (CloudHub, Runtime Fabric, or on-premise)
- A valid Intelligent Data API key

### 1. Import the Configuration

1. Open Anypoint Studio and create or open a Mule project.
2. Copy `connector-config.xml` into your project's `src/main/mule/` directory.
3. Anypoint Studio will automatically detect the new configuration file.

### 2. Configure the API Key

Add your API key to `src/main/resources/mule-app.properties`:

```properties
smartvm.apikey=your-api-key-here
```

For environment-specific deployments, use secure properties:

```properties
# mule-app.properties
smartvm.apikey=${secure::smartvm.apikey}
```

Then set the encrypted value in your secure properties file or CloudHub properties.

### 3. Verify the HTTP Request Configuration

The global `SmartVM_HTTP_Request_Config` element is pre-configured with:

- **Host:** `api.smartvmapi.com`
- **Port:** `443`
- **Protocol:** HTTPS with TLS
- **Default Headers:** `apikey` and `Content-Type: application/json`

No changes are needed unless you are connecting through a proxy.

### 4. Deploy

**CloudHub:**

1. Right-click the project in Anypoint Studio.
2. Select **Anypoint Platform > Deploy to CloudHub**.
3. Set the `smartvm.apikey` property under the **Properties** tab.
4. Click **Deploy Application**.

**Runtime Fabric:**

1. Build the application archive: `mvn clean package`.
2. Deploy via Anypoint Runtime Manager or the CLI.
3. Provide the `smartvm.apikey` property in the deployment configuration.

## DataWeave Mapping Examples

### Address Validation -- Transform Source Data

```dataweave
%dw 2.0
output application/json
---
{
    addressLine1: payload.street,
    addressLine2: payload.suite,
    city: payload.city,
    state: payload.stateProvince,
    postalCode: payload.zip,
    country: payload.countryCode
}
```

### Tax ID Validation -- Map from SAP Format

```dataweave
%dw 2.0
output application/json
---
{
    taxId: payload.STCD1,
    country: payload.LAND1,
    taxIdType: payload.STCDT default null
}
```

### Bank Account Validation -- Map from CSV Batch

```dataweave
%dw 2.0
output application/json
---
payload map {
    accountNumber: $.account_num,
    country: $.country_code,
    routingNumber: $.routing_num default null,
    iban: $.iban default null,
    bankCode: $.bank_code default null
}
```

### Business Registration Lookup -- Conditional Fields

```dataweave
%dw 2.0
output application/json
---
{
    companyName: payload.name,
    country: payload.country,
    (registrationNumber: payload.regNumber) if payload.regNumber?,
    (state: payload.state) if payload.state?
}
```

### Prohibited Party Screening -- Batch Processing

```dataweave
%dw 2.0
output application/json
---
payload.vendors map {
    entityName: $.vendorName,
    entityType: $.type default "organization",
    country: $.countryOfOrigin default null
}
```

## Error Handling

Each flow includes an `error-handler` block that catches `HTTP:CONNECTIVITY` and `HTTP:TIMEOUT` errors. Customize the error handling to fit your integration pattern:

```xml
<error-handler>
    <on-error-propagate type="HTTP:CONNECTIVITY, HTTP:TIMEOUT">
        <!-- Log, retry, or route to dead-letter queue -->
    </on-error-propagate>
    <on-error-propagate type="HTTP:UNAUTHORIZED">
        <!-- API key is invalid or expired -->
    </on-error-propagate>
    <on-error-propagate type="HTTP:BAD_REQUEST">
        <!-- Request payload validation failed -->
    </on-error-propagate>
</error-handler>
```

## Proxy Configuration

If your Mule runtime is behind a corporate proxy, add proxy settings to the HTTP Request Config:

```xml
<http:request-config name="SmartVM_HTTP_Request_Config">
    <http:request-connection
        host="${smartvm.api.host}"
        port="${smartvm.api.port}"
        protocol="HTTPS"
        tlsContext="SmartVM_TLS_Context">
        <http:proxy>
            <http:proxy host="${proxy.host}" port="${proxy.port}"
                        username="${proxy.user}" password="${proxy.password}" />
        </http:proxy>
    </http:request-connection>
</http:request-config>
```

## Support

- **Documentation:** [portal.smartvmapi.com/docs](https://portal.smartvmapi.com/docs)
- **API Status:** [status.smartvmapi.com](https://status.smartvmapi.com)
