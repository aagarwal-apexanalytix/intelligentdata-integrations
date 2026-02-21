# Intelligent Data API -- Oracle SDK

PL/SQL package and Oracle Integration Cloud (OIC) configuration for the
**apexanalytix Intelligent Data API**, providing vendor validation and
compliance checks from Oracle Database and Oracle Cloud environments.

## Getting an API Key

1. Sign up at **<https://portal.smartvmapi.com>**.
2. Navigate to **API Keys** and generate a new key.
3. Copy the key -- you will need it when configuring the package.

## Prerequisites

| Requirement | Details |
|---|---|
| Oracle Database | 11g R2 or later (12c+ recommended) |
| Packages | `UTL_HTTP`, `DBMS_LOB`, `DBMS_NETWORK_ACL_ADMIN` |
| Network | Outbound HTTPS (port 443) to `api.smartvmapi.com` |
| Oracle Wallet | Required for TLS -- must contain the CA certificate chain |

## Setup

### 1. Create the Oracle Wallet (for HTTPS)

Oracle requires a wallet containing trusted CA certificates for TLS connections.

```bash
# Create a new auto-login wallet
orapki wallet create \
  -wallet /opt/oracle/wallet \
  -pwd WalletPassword123 \
  -auto_login

# Add the CA certificate (download the root CA for api.smartvmapi.com)
orapki wallet add \
  -wallet /opt/oracle/wallet \
  -trusted_cert \
  -cert /path/to/ca-bundle.crt \
  -pwd WalletPassword123

# Verify contents
orapki wallet display -wallet /opt/oracle/wallet
```

If you use Oracle Cloud Infrastructure (OCI) Autonomous Database, the public
CA certificates are pre-loaded and no wallet setup is needed.

### 2. Configure the Network ACL

Grant your schema permission to make outbound HTTPS calls.

**Oracle 12c and later:**

```sql
BEGIN
    DBMS_NETWORK_ACL_ADMIN.APPEND_HOST_ACE(
        host       => 'api.smartvmapi.com',
        lower_port => 443,
        upper_port => 443,
        ace        => xs$ace_type(
                        privilege_list => xs$name_list('connect', 'resolve'),
                        principal_name => 'YOUR_SCHEMA',
                        principal_type => xs_acl.ptype_db
                      )
    );
END;
/
```

**Oracle 11g:**

```sql
BEGIN
    DBMS_NETWORK_ACL_ADMIN.CREATE_ACL(
        acl         => 'intelligentdata_acl.xml',
        description => 'ACL for Intelligent Data API',
        principal   => 'YOUR_SCHEMA',
        is_grant    => TRUE,
        privilege   => 'connect'
    );
    DBMS_NETWORK_ACL_ADMIN.ADD_PRIVILEGE(
        acl       => 'intelligentdata_acl.xml',
        principal => 'YOUR_SCHEMA',
        is_grant  => TRUE,
        privilege => 'resolve'
    );
    DBMS_NETWORK_ACL_ADMIN.ASSIGN_ACL(
        acl        => 'intelligentdata_acl.xml',
        host       => 'api.smartvmapi.com',
        lower_port => 443,
        upper_port => 443
    );
    COMMIT;
END;
/
```

### 3. Install the PL/SQL Package

Run `plsql-package.sql` as your application schema:

```bash
sqlplus your_schema/password@your_db @plsql-package.sql
```

### 4. Configure the Package

Call `init` once per session (or set the package variables directly):

```sql
BEGIN
    intelligentdata_pkg.init(
        p_api_key     => 'your-api-key-here',
        p_wallet_path => 'file:/opt/oracle/wallet',
        p_timeout     => 30
    );
END;
/
```

## Usage Examples

### Validate an Address

```sql
DECLARE
    l_result CLOB;
BEGIN
    l_result := intelligentdata_pkg.validate_address(
        p_address_line1 => '123 Main St',
        p_city          => 'Springfield',
        p_state         => 'IL',
        p_postal_code   => '62701',
        p_country       => 'US'
    );
    DBMS_OUTPUT.PUT_LINE(l_result);
END;
/
```

### Validate a Tax ID

```sql
DECLARE
    l_result CLOB;
BEGIN
    l_result := intelligentdata_pkg.validate_tax_id(
        p_tax_id      => '12-3456789',
        p_country     => 'US',
        p_tax_id_type => 'EIN'
    );
    DBMS_OUTPUT.PUT_LINE(l_result);
END;
/
```

### Validate a Bank Account

```sql
DECLARE
    l_result CLOB;
BEGIN
    l_result := intelligentdata_pkg.validate_bank_account(
        p_account_number => '1234567890',
        p_country        => 'US',
        p_routing_number => '021000021'
    );
    DBMS_OUTPUT.PUT_LINE(l_result);
END;
/
```

### Look Up a Business Registration

```sql
DECLARE
    l_result CLOB;
BEGIN
    l_result := intelligentdata_pkg.lookup_business(
        p_company_name => 'Acme Corporation',
        p_country      => 'US',
        p_state        => 'DE'
    );
    DBMS_OUTPUT.PUT_LINE(l_result);
END;
/
```

### Screen for Prohibited Parties (Sanctions)

```sql
DECLARE
    l_result CLOB;
BEGIN
    l_result := intelligentdata_pkg.check_sanctions(
        p_entity_name => 'John Doe',
        p_entity_type => 'individual'
    );
    DBMS_OUTPUT.PUT_LINE(l_result);
END;
/
```

### Check Disqualified Directors

```sql
DECLARE
    l_result CLOB;
BEGIN
    l_result := intelligentdata_pkg.check_directors(
        p_company_name        => 'Acme Corporation',
        p_country             => 'GB',
        p_registration_number => '12345678'
    );
    DBMS_OUTPUT.PUT_LINE(l_result);
END;
/
```

### Parse JSON with Oracle 12c+ JSON Functions

```sql
DECLARE
    l_result CLOB;
BEGIN
    l_result := intelligentdata_pkg.validate_address(
        p_address_line1 => '123 Main St',
        p_city          => 'Springfield',
        p_country       => 'US'
    );

    -- Extract a value using JSON_VALUE (Oracle 12c+)
    DBMS_OUTPUT.PUT_LINE(
        'Valid: ' || JSON_VALUE(l_result, '$.isValid')
    );
END;
/
```

### Use in a SQL Query (Pipelined)

```sql
-- Validate addresses from a table
SELECT
    v.vendor_id,
    v.address_line1,
    intelligentdata_pkg.validate_address(
        p_address_line1 => v.address_line1,
        p_city          => v.city,
        p_country       => v.country
    ) AS validation_result
FROM vendors v
WHERE v.needs_validation = 'Y';
```

> **Note:** Calling `UTL_HTTP` from SQL works but each row makes a network
> call. For bulk validation, use a PL/SQL loop with `BULK COLLECT` and process
> in batches to avoid overwhelming the API.

## Oracle Integration Cloud (OIC) -- REST Adapter

For OIC-based integrations, configure a REST adapter connection:

### Connection Setup

| Field | Value |
|---|---|
| Connection Name | `IntelligentData` |
| Connection Type | `REST API` |
| Connection URL | `https://api.smartvmapi.com` |
| Security Policy | `No Security Policy` |

### Add Custom Header

In the connection properties, add a request header:

| Header Name | Header Value |
|---|---|
| `apikey` | Your Intelligent Data API key |

### Integration Flow

1. **Trigger**: Receive a request (REST or app-driven).
2. **Map**: Transform source data to the API request schema.
3. **Invoke**: Call the `IntelligentData` connection.
   - Resource URI: `/api/address/validate` (or other endpoint)
   - Method: `POST`
   - Request payload: JSON with required fields
4. **Map**: Transform the API response to your target format.
5. **Reply**: Return the result.

### Sample Request Schema (Address)

```json
{
  "addressLine1": "123 Main St",
  "city": "Springfield",
  "state": "IL",
  "postalCode": "62701",
  "country": "US"
}
```

## Error Handling

The PL/SQL package raises application errors with distinct codes:

| Error Code | Meaning |
|---|---|
| `-20001` | HTTP error (non-2xx status); message includes status code and body |
| `-20002` | Rate limit exceeded (HTTP 429) |
| `-20003` | Request failed (network error, DNS failure, timeout) |
| `-20010` | Missing required fields: address validation |
| `-20011` | Missing required fields: tax-ID validation |
| `-20012` | Missing required fields: bank validation |
| `-20013` | Missing required fields: business lookup |
| `-20014` | Missing required fields: sanctions screening |
| `-20015` | Missing required fields: director check |

### Example Error Handling

```sql
DECLARE
    l_result CLOB;
BEGIN
    l_result := intelligentdata_pkg.validate_address(
        p_address_line1 => '123 Main St',
        p_city          => 'Springfield',
        p_country       => 'US'
    );
    DBMS_OUTPUT.PUT_LINE(l_result);
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -20001 THEN
            DBMS_OUTPUT.PUT_LINE('API error: ' || SQLERRM);
        ELSIF SQLCODE = -20002 THEN
            DBMS_OUTPUT.PUT_LINE('Rate limit hit. Retry after a delay.');
        ELSIF SQLCODE = -20003 THEN
            DBMS_OUTPUT.PUT_LINE('Network error: ' || SQLERRM);
        ELSE
            RAISE;
        END IF;
END;
/
```

## License

Copyright apexanalytix. All rights reserved.
