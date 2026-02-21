# Intelligent Data — Perplexity Function Calling

OpenAI-compatible function definitions for integrating the Intelligent Data API with Perplexity's sonar models.

## Python Example

```python
from openai import OpenAI
import requests
import json

INTELLIGENTDATA_API_KEY = "svm..."

# Load function definitions
with open("function-definitions.json") as f:
    tools = json.load(f)

# Configure Perplexity client (OpenAI-compatible)
client = OpenAI(
    api_key="YOUR_PERPLEXITY_API_KEY",
    base_url="https://api.perplexity.ai",
)

messages = [{"role": "user", "content": "Validate the address 10 Downing Street, London, GB"}]

response = client.chat.completions.create(
    model="sonar-pro",
    messages=messages,
    tools=tools,
)

# Handle tool calls
for tool_call in response.choices[0].message.tool_calls or []:
    fn = tool_call.function
    args = json.loads(fn.arguments)

    endpoints = {
        "validate_address": "/api/address/validate",
        "validate_tax_id": "/api/tax/validate",
        "validate_bank_account": "/api/bank/validate",
        "lookup_business": "/api/businessregistration/lookup",
        "check_sanctions": "/api/prohibited/lookup",
        "check_directors": "/api/disqualifieddirectors/validate",
    }

    result = requests.post(
        f"https://api.smartvmapi.com{endpoints[fn.name]}",
        headers={"apikey": INTELLIGENTDATA_API_KEY, "Content-Type": "application/json"},
        json=args,
    )

    messages.append(response.choices[0].message)
    messages.append({
        "role": "tool",
        "tool_call_id": tool_call.id,
        "content": json.dumps(result.json()),
    })

    final = client.chat.completions.create(
        model="sonar-pro",
        messages=messages,
    )
    print(final.choices[0].message.content)
```

## Notes

- Perplexity's sonar models support OpenAI-compatible function calling
- The function definitions are identical to the Grok/OpenAI format
- Use `sonar-pro` or `sonar` as the model name

## Files

| File | Purpose |
|------|---------|
| `function-definitions.json` | OpenAI-compatible tool definitions (6 functions) |

## Getting an API Key

1. Sign up at [portal.smartvmapi.com](https://portal.smartvmapi.com/auth/register)
2. Navigate to Dashboard > API Keys
3. Copy your API key (starts with `svm`)
