# Intelligent Data API -- Salesforce SDK

Apex integration for the **apexanalytix Intelligent Data API**, providing vendor
validation and compliance checks directly from Salesforce.

## Getting an API Key

1. Sign up at **<https://portal.smartvmapi.com>**.
2. Navigate to **API Keys** and generate a new key.
3. Copy the key -- you will need it when configuring the Named Credential.

## Prerequisites

| Requirement | Details |
|---|---|
| Salesforce Edition | Enterprise, Unlimited, or Developer |
| API Version | 58.0+ recommended |
| Remote Site Setting | `https://api.smartvmapi.com` |
| Named Credential | `IntelligentData` (included in this package) |

## Setup

### 1. Create a Remote Site Setting

**Setup > Security > Remote Site Settings > New**

| Field | Value |
|---|---|
| Remote Site Name | `IntelligentData` |
| Remote Site URL | `https://api.smartvmapi.com` |
| Active | Checked |

### 2. Deploy the Named Credential

Deploy `IntelligentData.namedCredential-meta.xml` via **SFDX**, **Metadata API**, or
**Change Set**.

```bash
# SFDX example
sf project deploy start \
  --source-dir force-app/main/default/namedCredentials/IntelligentData.namedCredential-meta.xml
```

After deployment, add the custom header containing your API key:

**Setup > Named Credentials > Intelligent Data API > Custom Headers**

| Header Name | Header Value |
|---|---|
| `apikey` | `<your API key>` |

### 3. Deploy the Apex Class

Deploy `IntelligentDataService.cls` to your org.

```bash
sf project deploy start \
  --source-dir force-app/main/default/classes/IntelligentDataService.cls
```

## Usage from Apex

### Validate an Address

```apex
Map<String, Object> result = IntelligentDataService.validateAddress(
    '123 Main St',    // addressLine1
    null,             // addressLine2
    'Springfield',    // city
    'IL',             // state
    '62701',          // postalCode
    'US'              // country
);
System.debug('Valid: ' + result.get('isValid'));
```

### Validate a Tax ID

```apex
Map<String, Object> result = IntelligentDataService.validateTaxId(
    '12-3456789',   // taxId
    'US',           // country
    'EIN'           // taxIdType (optional)
);
```

### Validate a Bank Account

```apex
Map<String, Object> result = IntelligentDataService.validateBankAccount(
    '1234567890',   // accountNumber
    'US',           // country
    '021000021',    // routingNumber (optional)
    null,           // iban (optional)
    null            // bankCode (optional)
);
```

### Look Up a Business Registration

```apex
Map<String, Object> result = IntelligentDataService.lookupBusiness(
    'Acme Corporation',  // companyName
    'US',                // country
    null,                // registrationNumber (optional)
    'DE'                 // state (optional)
);
```

### Screen for Prohibited Parties (Sanctions)

```apex
Map<String, Object> result = IntelligentDataService.checkSanctions(
    'John Doe',       // entityName
    'individual',     // entityType (optional)
    null              // country (optional)
);
```

### Check Disqualified Directors

```apex
Map<String, Object> result = IntelligentDataService.checkDirectors(
    'Acme Corporation',  // companyName
    'GB',                // country
    '12345678'           // registrationNumber (optional)
);
```

## Usage from Flow

You can invoke any method as an **Invocable Apex Action** by creating a thin
wrapper class:

```apex
public with sharing class IntelligentDataFlowActions {

    public class AddressInput {
        @InvocableVariable(required=true)  public String addressLine1;
        @InvocableVariable                 public String addressLine2;
        @InvocableVariable(required=true)  public String city;
        @InvocableVariable                 public String state;
        @InvocableVariable                 public String postalCode;
        @InvocableVariable(required=true)  public String country;
    }

    public class ValidationResult {
        @InvocableVariable public Boolean isValid;
        @InvocableVariable public String  rawJson;
    }

    @InvocableMethod(
        label='Validate Address (Intelligent Data)'
        description='Calls the apexanalytix Intelligent Data API to validate an address.'
    )
    public static List<ValidationResult> validateAddress(List<AddressInput> inputs) {
        List<ValidationResult> results = new List<ValidationResult>();
        for (AddressInput inp : inputs) {
            Map<String, Object> resp = IntelligentDataService.validateAddress(
                inp.addressLine1, inp.addressLine2,
                inp.city, inp.state, inp.postalCode, inp.country
            );
            ValidationResult vr = new ValidationResult();
            vr.isValid = (Boolean) resp.get('isValid');
            vr.rawJson = JSON.serialize(resp);
            results.add(vr);
        }
        return results;
    }
}
```

## Usage from an Apex Trigger

```apex
trigger AccountAfterInsert on Account (after insert) {
    for (Account acct : Trigger.new) {
        if (acct.BillingStreet != null && acct.BillingCountry != null) {
            // Callouts are not allowed in trigger context directly.
            // Enqueue a Queueable to perform the validation asynchronously.
            System.enqueueJob(new AddressValidationQueueable(acct.Id));
        }
    }
}
```

```apex
public class AddressValidationQueueable implements Queueable, Database.AllowsCallouts {

    private Id accountId;

    public AddressValidationQueueable(Id accountId) {
        this.accountId = accountId;
    }

    public void execute(QueueableContext ctx) {
        Account acct = [
            SELECT BillingStreet, BillingCity, BillingState,
                   BillingPostalCode, BillingCountry
            FROM Account
            WHERE Id = :accountId
            LIMIT 1
        ];

        try {
            Map<String, Object> result = IntelligentDataService.validateAddress(
                acct.BillingStreet, null,
                acct.BillingCity, acct.BillingState,
                acct.BillingPostalCode, acct.BillingCountry
            );
            // Store validation result on a custom field, create a Task, etc.
        } catch (IntelligentDataService.IntelligentDataException e) {
            System.debug(LoggingLevel.ERROR, 'Address validation failed: ' + e.getMessage());
        }
    }
}
```

## Error Handling

All methods throw `IntelligentDataService.IntelligentDataException` on:

- Missing required parameters
- HTTP errors (non-2xx status codes)
- Network / callout failures

Wrap calls in a `try/catch` block in production code.

## Limits

Salesforce enforces governor limits on callouts:

| Limit | Value |
|---|---|
| Max callouts per transaction | 100 |
| Max callout timeout | 120 seconds |
| Max response size | 12 MB |

For bulk operations, use `Queueable` or `Batchable` classes to stay within limits.

## License

Copyright apexanalytix. All rights reserved.
