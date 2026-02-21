# Intelligent Data API - Microsoft Dynamics 365 Plugin

Validate vendor master data directly from Dynamics 365 using the [apexanalytix Intelligent Data API](https://api.smartvmapi.com). This plugin runs server-side on entity Create/Update events to validate addresses, tax IDs, bank accounts, business registrations, sanctions screening, and disqualified directors.

## Getting an API Key

1. Sign up at [portal.smartvmapi.com](https://portal.smartvmapi.com)
2. Navigate to **API Keys** in the portal dashboard
3. Generate a new key and copy it immediately (it is shown only once)
4. Keep your key confidential. Do not commit it to source control.

## Prerequisites

- Dynamics 365 (online or on-premises 9.x+)
- Plugin Registration Tool (included in the [Power Platform CLI](https://learn.microsoft.com/en-us/power-platform/developer/cli/introduction) or the legacy SDK tools)
- .NET Framework 4.6.2+ (for the plugin assembly)
- NuGet packages:
  - `Microsoft.CrmSdk.CoreAssemblies` (>= 9.0)
  - `System.Text.Json` (>= 8.0)

## Custom Fields

Create these custom columns on the **Account** (or your Vendor) entity before registering the plugin:

| Display Name | Schema Name | Type |
|---|---|---|
| Tax ID | `new_taxid` | Single Line of Text |
| Tax ID Type | `new_taxidtype` | Single Line of Text |
| Bank Account Number | `new_bankaccountnumber` | Single Line of Text |
| Bank Routing Number | `new_bankroutingnumber` | Single Line of Text |
| Bank IBAN | `new_bankiban` | Single Line of Text |
| Bank Code | `new_bankcode` | Single Line of Text |
| Registration Number | `new_registrationnumber` | Single Line of Text |
| Address Validation Result | `new_addressvalidationresult` | Multiple Lines of Text |
| Tax Validation Result | `new_taxvalidationresult` | Multiple Lines of Text |
| Bank Validation Result | `new_bankvalidationresult` | Multiple Lines of Text |
| Sanctions Result | `new_sanctionsresult` | Multiple Lines of Text |
| Business Registration Result | `new_businessregistrationresult` | Multiple Lines of Text |
| Disqualified Directors Result | `new_disqualifieddirectorsresult` | Multiple Lines of Text |
| Last Validation Date | `new_lastvalidationdate` | Date and Time |

## Setup

### 1. Build the Plugin Assembly

Create a .NET Framework 4.6.2 Class Library project and add the `plugin.cs` file. Install the required NuGet packages:

```bash
dotnet add package Microsoft.CrmSdk.CoreAssemblies
dotnet add package System.Text.Json
```

Sign the assembly with a strong-name key:

```bash
sn -k IntelligentData.snk
```

Build in Release mode and note the path to the output DLL.

### 2. Register the Plugin

Open the **Plugin Registration Tool** and connect to your Dynamics 365 environment.

1. Click **Register** > **Register New Assembly**
2. Browse to the built DLL, select **Sandbox** isolation mode and **Database** storage
3. Click **Register Selected Plugins**

### 3. Register Plugin Steps

Register the following steps on the `IntelligentDataPlugin`:

| Message | Primary Entity | Stage | Mode |
|---|---|---|---|
| Create | account | Post-Operation | Asynchronous |
| Update | account | Post-Operation | Asynchronous |

For each step:
1. Right-click the plugin and select **Register New Step**
2. Set the **Secure Configuration** to your Intelligent Data API key (plain text)
3. Select **Asynchronous** execution mode so the plugin does not block the user
4. Optionally set **Filtering Attributes** to only trigger on relevant fields (e.g., `address1_line1,address1_country,new_taxid,name`)

## Usage Examples

### Standalone C# Usage (Outside the Plugin)

You can also use the helper methods directly from custom code or a console application:

```csharp
// Instantiate the plugin class (normally done by the D365 runtime)
var plugin = new IntelligentDataPlugin("", "your-api-key-here");

// Validate an address
string addressResult = plugin.ValidateAddress(
    addressLine1: "100 N Main St",
    city: "Greensboro",
    country: "US",
    state: "NC",
    postalCode: "27401"
);
Console.WriteLine(addressResult);

// Validate a tax ID
string taxResult = plugin.ValidateTaxId(
    taxId: "12-3456789",
    country: "US",
    taxIdType: "EIN"
);
Console.WriteLine(taxResult);

// Validate a bank account
string bankResult = plugin.ValidateBankAccount(
    accountNumber: "1234567890",
    country: "US",
    routingNumber: "021000021"
);
Console.WriteLine(bankResult);

// Business registration lookup
string regResult = plugin.LookupBusinessRegistration(
    companyName: "Acme Corp",
    country: "US",
    state: "DE"
);
Console.WriteLine(regResult);

// Sanctions screening
string sanctionsResult = plugin.CheckProhibitedParties(
    entityName: "Acme Corp",
    entityType: "organization",
    country: "US"
);
Console.WriteLine(sanctionsResult);

// Disqualified directors check
string directorsResult = plugin.CheckDisqualifiedDirectors(
    companyName: "Acme Corp",
    country: "GB",
    registrationNumber: "12345678"
);
Console.WriteLine(directorsResult);
```

### Power Platform Custom Connector

You can also expose the Intelligent Data API as a Custom Connector for use in Power Automate and Power Apps:

1. Go to **Power Automate** > **Data** > **Custom connectors**
2. Click **New custom connector** > **Create from blank**
3. Set the host to `api.smartvmapi.com` and base URL to `/`
4. Under **Security**, choose **API Key** authentication:
   - Parameter label: `API Key`
   - Parameter name: `apikey`
   - Parameter location: `Header`
5. Define actions for each endpoint:

| Action | Method | Path |
|---|---|---|
| ValidateAddress | POST | `/api/address/validate` |
| ValidateTaxId | POST | `/api/tax/validate` |
| ValidateBankAccount | POST | `/api/bank/validate` |
| LookupBusinessRegistration | POST | `/api/businessregistration/lookup` |
| CheckProhibitedParties | POST | `/api/prohibited/lookup` |
| CheckDisqualifiedDirectors | POST | `/api/disqualifieddirectors/validate` |

6. For each action, define the request body schema matching the required and optional fields
7. Test each action, then click **Create connector**

### Power Automate Flow Example

After creating the custom connector, build a flow that triggers on Account creation:

1. **Trigger**: When a row is added (Dataverse) - Account table
2. **Action**: Intelligent Data API - ValidateAddress
3. **Action**: Intelligent Data API - CheckProhibitedParties
4. **Action**: Update a row (Dataverse) - write results back to the Account

## Troubleshooting

- **Plugin fails silently**: Check the **System Jobs** view for async plugin errors. The plugin writes details to the Tracing Service.
- **401 Unauthorized**: Verify the API key in the step's Secure Configuration is correct and active.
- **Timeout errors**: The plugin uses a 30-second timeout. For environments with high latency, consider increasing it or running validations in a separate background flow.
- **Sandbox restrictions**: The plugin uses `HttpClient`, which is allowed in Dynamics 365 sandbox mode as of v9.x. Ensure your organization has not disabled external HTTP calls.

## Reference

- [Intelligent Data API Documentation](https://portal.smartvmapi.com)
- [Dynamics 365 Plugin Development](https://learn.microsoft.com/en-us/power-apps/developer/data-platform/plug-ins)
- [Plugin Registration Tool](https://learn.microsoft.com/en-us/power-apps/developer/data-platform/download-tools-nuget)
