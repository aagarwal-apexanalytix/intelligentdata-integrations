# Intelligent Data API — Integration Examples

Integration examples and connector specs for 25+ platforms. Part of the [Intelligent Data API](https://portal.smartvmapi.com) by apexanalytix.

## AI Assistants

| Platform | Type | Directory |
|----------|------|-----------|
| [ChatGPT](chatgpt/) | Custom GPT with Actions | `chatgpt/` |
| [Microsoft Copilot](copilot/) | Declarative Agent Plugin | `copilot/` |
| [Google Gemini](gemini/) | Function Calling | `gemini/` |
| [Grok (xAI)](grok/) | Function Calling | `grok/` |
| [Perplexity](perplexity/) | Function Calling | `perplexity/` |

> For Claude MCP, see the standalone repo: [intelligentdata-mcp](https://github.com/aagarwal-apexanalytix/intelligentdata-mcp)

## Workflow Automation

| Platform | Type | Directory |
|----------|------|-----------|
| [Make (Integromat)](make/) | Custom App | `make/` |
| [Power Automate](power-automate/) | Custom Connector | `power-automate/` |

> For n8n, see: [intelligentdata-n8n](https://github.com/aagarwal-apexanalytix/intelligentdata-n8n)
> For Zapier, see: [intelligentdata-zapier](https://github.com/aagarwal-apexanalytix/intelligentdata-zapier)

## Enterprise Systems

| Platform | Type | Directory |
|----------|------|-----------|
| [Salesforce](salesforce/) | Apex Class + Named Credential | `salesforce/` |
| [SAP](sap/) | ABAP Class + BTP Destination | `sap/` |
| [Oracle](oracle/) | PL/SQL Package | `oracle/` |
| [Dynamics 365](dynamics365/) | C# Plugin | `dynamics365/` |
| [NetSuite](netsuite/) | SuiteScript 2.0 RESTlet | `netsuite/` |
| [Workday](workday/) | Enterprise Interface Builder | `workday/` |
| [ServiceNow](servicenow/) | Script Include | `servicenow/` |
| [HubSpot](hubspot/) | Workflow Action | `hubspot/` |

## Data Platforms

| Platform | Type | Directory |
|----------|------|-----------|
| [Snowflake](snowflake/) | External Functions + Python UDFs | `snowflake/` |
| [Databricks](databricks/) | Unity Catalog Functions | `databricks/` |
| [BigQuery](bigquery/) | Remote Functions | `bigquery/` |

## Middleware & iPaaS

| Platform | Type | Directory |
|----------|------|-----------|
| [MuleSoft](mulesoft/) | Mule 4 Connector | `mulesoft/` |
| [Dell Boomi](boomi/) | HTTP Client Connector | `boomi/` |
| [Informatica](informatica/) | IICS REST V2 Connector | `informatica/` |
| [Workato](workato/) | Custom Connector | `workato/` |

## Procurement Platforms

| Platform | Type | Directory |
|----------|------|-----------|
| [Coupa](coupa/) | CIP Integration | `coupa/` |
| [SAP Ariba](ariba/) | Integration Toolkit | `ariba/` |
| [Jaggaer](jaggaer/) | REST Integration | `jaggaer/` |

## Developer SDKs (separate repos)

| Language | Repository |
|----------|------------|
| Python | [intelligentdata-python](https://github.com/aagarwal-apexanalytix/intelligentdata-python) |
| Node.js | [intelligentdata-node](https://github.com/aagarwal-apexanalytix/intelligentdata-node) |
| Go | [intelligentdata-go](https://github.com/aagarwal-apexanalytix/intelligentdata-go) |

## Authentication

All integrations use the same API key authentication:

```
Header: apikey: YOUR_API_KEY
```

Get your free API key at [portal.smartvmapi.com](https://portal.smartvmapi.com/auth/register).

## License

MIT
