# Intelligent Data -- Databricks Integration

Integrate the **Intelligent Data API** by [apexanalytix](https://portal.smartvmapi.com) into your Databricks environment. Validate addresses, tax IDs, and bank accounts; look up business registrations and sanctions lists; and screen for disqualified directors -- all directly from SQL or PySpark.

**Base URL:** `https://api.smartvmapi.com`
**Authentication:** `apikey` request header

---

## Table of Contents

1. [Getting an API Key](#getting-an-api-key)
2. [Setup](#setup)
3. [Unity Catalog SQL Functions](#unity-catalog-sql-functions)
4. [PySpark Notebook Usage](#pyspark-notebook-usage)
5. [Available Functions](#available-functions)
6. [Rate Limits and Best Practices](#rate-limits-and-best-practices)

---

## Getting an API Key

1. Visit [portal.smartvmapi.com](https://portal.smartvmapi.com) and create an account.
2. Navigate to **API Keys** in the portal dashboard.
3. Click **Generate New Key** and copy the key value.
4. Store the key securely -- it will not be shown again.

---

## Setup

### Step 1 -- Create a Databricks Secret Scope

Use the Databricks CLI or the Secrets API to create a scope and store your API key.

```bash
# Install the Databricks CLI if you haven't already
pip install databricks-cli

# Configure authentication
databricks configure --token

# Create the secret scope
databricks secrets create-scope --scope intelligentdata

# Store your API key
databricks secrets put --scope intelligentdata --key api_key --string-value "YOUR_API_KEY_HERE"
```

Alternatively, from a Databricks notebook:

```python
# This only works in interactive notebooks (not jobs)
dbutils.secrets.put(scope="intelligentdata", key="api_key", string_value="YOUR_API_KEY_HERE")
```

### Step 2 -- Run the Unity Catalog Function SQL

Open the file `unity-catalog-function.sql` in a Databricks SQL editor or notebook. Before running:

1. **Replace `catalog.schema`** with your target Unity Catalog catalog and schema (e.g., `main.intelligentdata`).
2. Execute all `CREATE OR REPLACE FUNCTION` statements.
3. Verify the functions are registered:

```sql
SHOW FUNCTIONS IN catalog.schema LIKE 'intelligentdata_*';
```

### Step 3 -- Verify Connectivity

```sql
SELECT catalog.schema.intelligentdata_validate_address(
    '100 Main Street',
    'Dallas',
    'US',
    NULL,
    'TX',
    '75201'
) AS result;
```

---

## Unity Catalog SQL Functions

Once registered, call the functions from any SQL query, notebook, or BI tool connected to your Databricks workspace.

### Validate Addresses

```sql
SELECT
    v.vendor_id,
    v.vendor_name,
    catalog.schema.intelligentdata_validate_address(
        v.address_line1,
        v.city,
        v.country,
        v.address_line2,
        v.state,
        v.postal_code
    ) AS address_result
FROM catalog.schema.vendor_master v
WHERE v.country IS NOT NULL
LIMIT 100;
```

### Validate Tax IDs

```sql
SELECT
    s.supplier_id,
    s.tax_id,
    catalog.schema.intelligentdata_validate_tax(s.tax_id, 'US') AS tax_result
FROM catalog.schema.suppliers s
WHERE s.country = 'US' AND s.tax_id IS NOT NULL;
```

### Validate Bank Accounts

```sql
SELECT
    p.payee_id,
    catalog.schema.intelligentdata_validate_bank(
        p.account_number,
        p.country,
        p.routing_number,
        p.iban,
        NULL
    ) AS bank_result
FROM catalog.schema.payee_accounts p;
```

### Screen Against Sanctions Lists

```sql
SELECT
    v.vendor_id,
    v.vendor_name,
    catalog.schema.intelligentdata_lookup_prohibited(
        v.vendor_name,
        'organization',
        v.country
    ) AS sanctions_result
FROM catalog.schema.vendor_master v;
```

### Parse JSON Results

The functions return JSON strings. Use Databricks built-in JSON functions to extract fields:

```sql
SELECT
    v.vendor_id,
    result.*
FROM (
    SELECT
        vendor_id,
        from_json(
            catalog.schema.intelligentdata_validate_address(
                address_line1, city, country, address_line2, state, postal_code
            ),
            'status STRING, matchScore DOUBLE, normalizedAddress STRING'
        ) AS result
    FROM catalog.schema.vendor_master
    WHERE country IS NOT NULL
    LIMIT 50
) v;
```

---

## PySpark Notebook Usage

For batch processing or more control over concurrency, call the API directly from PySpark.

### Basic Single-Record Call

```python
import requests
import json

# Retrieve the API key from the secret scope
api_key = dbutils.secrets.get(scope="intelligentdata", key="api_key")

BASE_URL = "https://api.smartvmapi.com"
HEADERS = {
    "apikey": api_key,
    "Content-Type": "application/json"
}

# Validate a single address
response = requests.post(
    f"{BASE_URL}/api/address/validate",
    headers=HEADERS,
    json={
        "addressLine1": "1600 Amphitheatre Parkway",
        "city": "Mountain View",
        "country": "US",
        "state": "CA",
        "postalCode": "94043"
    },
    timeout=30
)

result = response.json()
print(json.dumps(result, indent=2))
```

### Batch Processing with PySpark UDF

```python
import requests
import json
from pyspark.sql.functions import udf, col
from pyspark.sql.types import StringType

api_key = dbutils.secrets.get(scope="intelligentdata", key="api_key")
BASE_URL = "https://api.smartvmapi.com"

@udf(returnType=StringType())
def validate_address(address_line1, city, country, state, postal_code):
    """Validate an address via the Intelligent Data API."""
    payload = {
        "addressLine1": address_line1,
        "city": city,
        "country": country,
    }
    if state:
        payload["state"] = state
    if postal_code:
        payload["postalCode"] = postal_code

    try:
        resp = requests.post(
            f"{BASE_URL}/api/address/validate",
            headers={"apikey": api_key, "Content-Type": "application/json"},
            json=payload,
            timeout=30
        )
        resp.raise_for_status()
        return resp.text
    except Exception as e:
        return json.dumps({"error": str(e)})


# Read vendor data from a Delta table
vendors_df = spark.read.table("catalog.schema.vendor_master")

# Apply validation (Spark will parallelize across partitions)
validated_df = vendors_df.withColumn(
    "address_validation",
    validate_address(
        col("address_line1"),
        col("city"),
        col("country"),
        col("state"),
        col("postal_code")
    )
)

# Write results back to Delta
validated_df.write.mode("overwrite").saveAsTable("catalog.schema.vendor_master_validated")
```

### Batch Processing with mapInPandas (Higher Throughput)

```python
import requests
import json
import pandas as pd

api_key = dbutils.secrets.get(scope="intelligentdata", key="api_key")
BASE_URL = "https://api.smartvmapi.com"
HEADERS = {"apikey": api_key, "Content-Type": "application/json"}

def validate_addresses_batch(iterator):
    """Process address validation in micro-batches using mapInPandas."""
    for pdf in iterator:
        results = []
        for _, row in pdf.iterrows():
            payload = {
                "addressLine1": row["address_line1"],
                "city": row["city"],
                "country": row["country"],
            }
            if pd.notna(row.get("state")):
                payload["state"] = row["state"]
            if pd.notna(row.get("postal_code")):
                payload["postalCode"] = row["postal_code"]

            try:
                resp = requests.post(
                    f"{BASE_URL}/api/address/validate",
                    headers=HEADERS,
                    json=payload,
                    timeout=30
                )
                resp.raise_for_status()
                results.append(resp.text)
            except Exception as e:
                results.append(json.dumps({"error": str(e)}))

        pdf["address_validation"] = results
        yield pdf

vendors_df = spark.read.table("catalog.schema.vendor_master")

validated_df = vendors_df.mapInPandas(
    validate_addresses_batch,
    schema=vendors_df.schema.add("address_validation", "string")
)

validated_df.write.mode("overwrite").saveAsTable("catalog.schema.vendor_master_validated")
```

### All Six API Calls (Quick Reference)

```python
import requests
import json

api_key = dbutils.secrets.get(scope="intelligentdata", key="api_key")
BASE_URL = "https://api.smartvmapi.com"
HEADERS = {"apikey": api_key, "Content-Type": "application/json"}

def call_api(endpoint, payload):
    resp = requests.post(f"{BASE_URL}{endpoint}", headers=HEADERS, json=payload, timeout=30)
    resp.raise_for_status()
    return resp.json()

# 1. Address Validation
address_result = call_api("/api/address/validate", {
    "addressLine1": "100 Main Street",
    "city": "Dallas",
    "country": "US",
    "state": "TX",
    "postalCode": "75201"
})

# 2. Tax ID Validation
tax_result = call_api("/api/tax/validate", {
    "taxId": "123456789",
    "country": "US",
    "taxIdType": "EIN"
})

# 3. Bank Account Validation
bank_result = call_api("/api/bank/validate", {
    "accountNumber": "1234567890",
    "country": "US",
    "routingNumber": "021000021"
})

# 4. Business Registration Lookup
biz_result = call_api("/api/businessregistration/lookup", {
    "companyName": "Acme Corporation",
    "country": "US",
    "state": "DE"
})

# 5. Prohibited / Sanctions Screening
sanctions_result = call_api("/api/prohibited/lookup", {
    "entityName": "Acme Corporation",
    "entityType": "organization",
    "country": "US"
})

# 6. Disqualified Directors Check
directors_result = call_api("/api/disqualifieddirectors/validate", {
    "companyName": "Acme Ltd",
    "country": "GB",
    "registrationNumber": "12345678"
})
```

---

## Available Functions

| Unity Catalog Function | API Endpoint | Required Parameters |
|---|---|---|
| `intelligentdata_validate_address` | `POST /api/address/validate` | `address_line1`, `city`, `country` |
| `intelligentdata_validate_tax` | `POST /api/tax/validate` | `tax_id`, `country` |
| `intelligentdata_validate_bank` | `POST /api/bank/validate` | `account_number`, `country` |
| `intelligentdata_lookup_business` | `POST /api/businessregistration/lookup` | `company_name`, `country` |
| `intelligentdata_lookup_prohibited` | `POST /api/prohibited/lookup` | `entity_name` |
| `intelligentdata_validate_directors` | `POST /api/disqualifieddirectors/validate` | `company_name`, `country` |

---

## Rate Limits and Best Practices

- **Concurrency:** Unity Catalog Python UDFs execute per row. For large tables, consider repartitioning your DataFrame before applying the UDF to control parallelism.
- **Timeouts:** All functions use a 30-second timeout. For bulk workloads, use `mapInPandas` with retry logic.
- **Caching:** If you validate the same records repeatedly, persist results in a Delta table and perform incremental validation on new/changed rows only.
- **Error handling:** Functions return a JSON object with an `"error"` key on failure. Filter these in downstream queries:
  ```sql
  SELECT * FROM results WHERE result NOT LIKE '%"error"%';
  ```
- **Cost:** Each function call consumes one API credit. Monitor usage in the [Intelligent Data Portal](https://portal.smartvmapi.com).
