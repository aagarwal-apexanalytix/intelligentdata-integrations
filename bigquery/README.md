# Intelligent Data -- Google BigQuery Integration

Integrate the **Intelligent Data API** by [apexanalytix](https://portal.smartvmapi.com) into Google BigQuery using **Remote Functions**. Validate addresses, tax IDs, and bank accounts; look up business registrations and sanctions lists; and screen for disqualified directors -- all from standard SQL.

**Base URL:** `https://api.smartvmapi.com`
**Authentication:** `apikey` request header

---

## Table of Contents

1. [Getting an API Key](#getting-an-api-key)
2. [Architecture](#architecture)
3. [Setup](#setup)
4. [BigQuery SQL Usage](#bigquery-sql-usage)
5. [Available Functions](#available-functions)
6. [Rate Limits and Best Practices](#rate-limits-and-best-practices)

---

## Getting an API Key

1. Visit [portal.smartvmapi.com](https://portal.smartvmapi.com) and create an account.
2. Navigate to **API Keys** in the portal dashboard.
3. Click **Generate New Key** and copy the key value.
4. Store the key securely -- it will not be shown again.

---

## Architecture

BigQuery Remote Functions cannot call external APIs directly. The integration uses a **Cloud Function** as a proxy:

```
BigQuery SQL
    |
    v
BigQuery Remote Function
    |
    v
Cloud Resource Connection
    |
    v
Cloud Function (Python, gen2)
    |
    v
Intelligent Data API (https://api.smartvmapi.com)
```

The Cloud Function reads the API key from **Secret Manager**, receives batched rows from BigQuery, calls the Intelligent Data API for each row, and returns the results.

---

## Setup

### Step 1 -- Store the API Key in Secret Manager

```bash
# Enable the Secret Manager API
gcloud services enable secretmanager.googleapis.com

# Create the secret
echo -n "YOUR_API_KEY_HERE" | gcloud secrets create intelligentdata-api-key \
    --data-file=- \
    --replication-policy="automatic"
```

### Step 2 -- Deploy the Cloud Function

Create a directory for the Cloud Function source code.

**main.py:**

```python
"""
Cloud Function proxy for the Intelligent Data API by apexanalytix.
Receives BigQuery Remote Function calls and forwards them to the API.
"""

import json
import os
import requests
import functions_framework
from google.cloud import secretmanager


# Cache the API key across invocations
_api_key = None


def get_api_key():
    global _api_key
    if _api_key is not None:
        return _api_key
    client = secretmanager.SecretManagerServiceClient()
    project_id = os.environ.get("GCP_PROJECT", os.environ.get("GOOGLE_CLOUD_PROJECT"))
    secret_name = f"projects/{project_id}/secrets/intelligentdata-api-key/versions/latest"
    response = client.access_secret_version(name=secret_name)
    _api_key = response.payload.data.decode("UTF-8").strip()
    return _api_key


BASE_URL = "https://api.smartvmapi.com"

ENDPOINT_CONFIG = {
    "validate_address": {
        "path": "/api/address/validate",
        "params": [
            "addressLine1", "city", "country",
            "addressLine2", "state", "postalCode",
        ],
    },
    "validate_tax": {
        "path": "/api/tax/validate",
        "params": ["taxId", "country", "taxIdType"],
    },
    "validate_bank": {
        "path": "/api/bank/validate",
        "params": [
            "accountNumber", "country",
            "routingNumber", "iban", "bankCode",
        ],
    },
    "lookup_business": {
        "path": "/api/businessregistration/lookup",
        "params": ["companyName", "country", "registrationNumber", "state"],
    },
    "lookup_prohibited": {
        "path": "/api/prohibited/lookup",
        "params": ["entityName", "entityType", "country"],
    },
    "validate_directors": {
        "path": "/api/disqualifieddirectors/validate",
        "params": ["companyName", "country", "registrationNumber"],
    },
}


@functions_framework.http
def handle_request(request):
    """Entry point for BigQuery Remote Function calls."""
    try:
        body = request.get_json(silent=True)
        if not body:
            return json.dumps({"errorMessage": "Empty request body"}), 400

        user_context = body.get("userDefinedContext", {})
        endpoint_key = user_context.get("endpoint")

        if endpoint_key not in ENDPOINT_CONFIG:
            return json.dumps({
                "errorMessage": f"Unknown endpoint: {endpoint_key}"
            }), 400

        config = ENDPOINT_CONFIG[endpoint_key]
        api_key = get_api_key()
        headers = {"apikey": api_key, "Content-Type": "application/json"}

        calls = body.get("calls", [])
        replies = []

        for call in calls:
            payload = {}
            for i, param_name in enumerate(config["params"]):
                if i < len(call) and call[i] is not None:
                    payload[param_name] = call[i]

            try:
                resp = requests.post(
                    f"{BASE_URL}{config['path']}",
                    headers=headers,
                    json=payload,
                    timeout=30,
                )
                resp.raise_for_status()
                replies.append(json.dumps(resp.json()))
            except requests.exceptions.RequestException as e:
                replies.append(json.dumps({"error": str(e)}))

        return json.dumps({"replies": replies}), 200

    except Exception as e:
        return json.dumps({"errorMessage": str(e)}), 500
```

**requirements.txt:**

```
functions-framework==3.*
requests>=2.31,<3
google-cloud-secret-manager>=2.18,<3
```

**Deploy the function:**

```bash
# Enable required APIs
gcloud services enable cloudfunctions.googleapis.com cloudbuild.googleapis.com

# Deploy (gen2, Python 3.12)
gcloud functions deploy intelligentdata-proxy \
    --gen2 \
    --runtime=python312 \
    --region=us-central1 \
    --source=. \
    --entry-point=handle_request \
    --trigger-http \
    --no-allow-unauthenticated \
    --memory=256Mi \
    --timeout=120s \
    --set-env-vars="GCP_PROJECT=YOUR_PROJECT"
```

Grant the Cloud Function access to the secret:

```bash
# Get the Cloud Function's service account
CF_SA=$(gcloud functions describe intelligentdata-proxy \
    --region=us-central1 --gen2 --format='value(serviceConfig.serviceAccountEmail)')

# Grant secret accessor role
gcloud secrets add-iam-policy-binding intelligentdata-api-key \
    --member="serviceAccount:${CF_SA}" \
    --role="roles/secretmanager.secretAccessor"
```

Note the Cloud Function URL from the output -- you will need it for the next step:

```bash
gcloud functions describe intelligentdata-proxy \
    --region=us-central1 --gen2 --format='value(serviceConfig.uri)'
```

### Step 3 -- Create the BigQuery Cloud Resource Connection

```bash
# Enable the BigQuery Connection API
gcloud services enable bigqueryconnection.googleapis.com

# Create the connection
bq mk --connection \
    --connection_type=CLOUD_RESOURCE \
    --location=US \
    intelligentdata_connection

# Get the connection's service account
BQ_SA=$(bq show --connection --format=json US.intelligentdata_connection \
    | python3 -c "import sys,json; print(json.load(sys.stdin)['cloudResource']['serviceAccountId'])")

echo "BigQuery connection service account: ${BQ_SA}"

# Grant the connection's service account permission to invoke the Cloud Function
gcloud functions add-invoker-policy-binding intelligentdata-proxy \
    --region=us-central1 \
    --member="serviceAccount:${BQ_SA}"
```

### Step 4 -- Create the Remote Functions

Open `remote-function.sql` in the BigQuery console or `bq` CLI. Replace the placeholders:

| Placeholder | Example Value |
|---|---|
| `YOUR_PROJECT` | `my-gcp-project` |
| `YOUR_DATASET` | `intelligentdata` |
| `YOUR_LOCATION` | `US` |
| `YOUR_CF_URL` | `https://intelligentdata-proxy-abc123-uc.a.run.app` |

Then execute all six `CREATE OR REPLACE FUNCTION` statements.

### Step 5 -- Verify

```sql
SELECT `my-gcp-project.intelligentdata.intelligentdata_validate_address`(
    '100 Main Street',
    'Dallas',
    'US',
    NULL,
    'TX',
    '75201'
) AS result;
```

---

## BigQuery SQL Usage

### Validate Addresses

```sql
SELECT
    v.vendor_id,
    v.vendor_name,
    `project.dataset.intelligentdata_validate_address`(
        v.address_line1,
        v.city,
        v.country,
        v.address_line2,
        v.state,
        v.postal_code
    ) AS address_result
FROM `project.dataset.vendor_master` v
WHERE v.country IS NOT NULL
LIMIT 100;
```

### Validate Tax IDs

```sql
SELECT
    s.supplier_id,
    s.tax_id,
    `project.dataset.intelligentdata_validate_tax`(
        s.tax_id,
        'US',
        NULL
    ) AS tax_result
FROM `project.dataset.suppliers` s
WHERE s.country = 'US' AND s.tax_id IS NOT NULL;
```

### Validate Bank Accounts

```sql
SELECT
    p.payee_id,
    `project.dataset.intelligentdata_validate_bank`(
        p.account_number,
        p.country,
        p.routing_number,
        p.iban,
        NULL
    ) AS bank_result
FROM `project.dataset.payee_accounts` p;
```

### Look Up Business Registrations

```sql
SELECT
    v.vendor_id,
    v.company_name,
    `project.dataset.intelligentdata_lookup_business`(
        v.company_name,
        v.country,
        v.registration_number,
        v.state
    ) AS registration_data
FROM `project.dataset.vendor_master` v
WHERE v.company_name IS NOT NULL
LIMIT 50;
```

### Screen Against Sanctions Lists

```sql
SELECT
    v.vendor_id,
    v.vendor_name,
    `project.dataset.intelligentdata_lookup_prohibited`(
        v.vendor_name,
        'organization',
        v.country
    ) AS sanctions_result
FROM `project.dataset.vendor_master` v
LIMIT 100;
```

### Check for Disqualified Directors

```sql
SELECT
    v.vendor_id,
    v.company_name,
    `project.dataset.intelligentdata_validate_directors`(
        v.company_name,
        v.country,
        v.registration_number
    ) AS directors_check
FROM `project.dataset.vendor_master` v
WHERE v.country = 'GB'
LIMIT 50;
```

### Extract Fields from JSON Results

BigQuery returns `JSON` type from remote functions. Use `JSON_VALUE` and `JSON_QUERY` to extract fields:

```sql
SELECT
    v.vendor_id,
    v.vendor_name,
    JSON_VALUE(result, '$.status') AS validation_status,
    CAST(JSON_VALUE(result, '$.matchScore') AS FLOAT64) AS match_score,
    JSON_VALUE(result, '$.normalizedAddress') AS normalized_address
FROM (
    SELECT
        vendor_id,
        vendor_name,
        `project.dataset.intelligentdata_validate_address`(
            address_line1, city, country, address_line2, state, postal_code
        ) AS result
    FROM `project.dataset.vendor_master`
    WHERE country IS NOT NULL
    LIMIT 50
) v;
```

### Write Results to a Destination Table

```sql
CREATE OR REPLACE TABLE `project.dataset.vendor_address_validated` AS
SELECT
    v.vendor_id,
    v.vendor_name,
    v.address_line1,
    v.city,
    v.state,
    v.postal_code,
    v.country,
    `project.dataset.intelligentdata_validate_address`(
        v.address_line1, v.city, v.country, v.address_line2, v.state, v.postal_code
    ) AS validation_result,
    CURRENT_TIMESTAMP() AS validated_at
FROM `project.dataset.vendor_master` v
WHERE v.country IS NOT NULL;
```

---

## Available Functions

| BigQuery Function | API Endpoint | Required Parameters |
|---|---|---|
| `intelligentdata_validate_address` | `POST /api/address/validate` | `address_line1`, `city`, `country` |
| `intelligentdata_validate_tax` | `POST /api/tax/validate` | `tax_id`, `country` |
| `intelligentdata_validate_bank` | `POST /api/bank/validate` | `account_number`, `country` |
| `intelligentdata_lookup_business` | `POST /api/businessregistration/lookup` | `company_name`, `country` |
| `intelligentdata_lookup_prohibited` | `POST /api/prohibited/lookup` | `entity_name` |
| `intelligentdata_validate_directors` | `POST /api/disqualifieddirectors/validate` | `company_name`, `country` |

For optional parameters, pass `NULL` when you do not have a value.

---

## Rate Limits and Best Practices

- **Batching:** BigQuery automatically batches rows when calling remote functions. The Cloud Function processes each batch and returns all results at once. This is significantly more efficient than row-by-row calls.
- **Timeouts:** The Cloud Function has a 120-second timeout. For very large tables, apply a `LIMIT` or filter rows with `WHERE` to control batch sizes.
- **Caching results:** For repeated validation of the same data, write results to a destination table (see example above) and perform incremental validation on new/changed rows only.
- **Error handling:** On API failures, the function returns a JSON object with an `"error"` key. Filter these in downstream queries:
  ```sql
  SELECT *
  FROM results
  WHERE JSON_VALUE(validation_result, '$.error') IS NULL;
  ```
- **Cost considerations:**
  - Each row processed by a remote function triggers one API call (one credit).
  - Cloud Functions gen2 pricing applies (per invocation + compute time).
  - Monitor your API usage in the [Intelligent Data Portal](https://portal.smartvmapi.com).
- **Concurrency:** Cloud Functions gen2 supports up to 1,000 concurrent instances by default. If you need higher throughput, increase the max-instances setting:
  ```bash
  gcloud functions deploy intelligentdata-proxy \
      --gen2 --region=us-central1 --max-instances=500
  ```
- **Security:** The Cloud Function is deployed with `--no-allow-unauthenticated`. Only the BigQuery connection's service account (granted `roles/cloudfunctions.invoker`) can invoke it. The API key is stored in Secret Manager and never exposed in SQL or logs.
