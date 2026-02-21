# Intelligent Data — Google Gemini Function Calling

Function declarations for integrating the Intelligent Data API with Google Gemini models.

## Python Example

```python
import google.generativeai as genai
import requests
import json

API_KEY = "svm..."

# Load function declarations
with open("function-declarations.json") as f:
    declarations = json.load(f)

# Configure Gemini
genai.configure(api_key="YOUR_GEMINI_API_KEY")
model = genai.GenerativeModel(
    "gemini-2.0-flash",
    tools=[genai.protos.Tool(function_declarations=declarations)],
)

chat = model.start_chat()
response = chat.send_message("Validate the address 1600 Amphitheatre Parkway, Mountain View, CA 94043, US")

# Handle function call
for part in response.parts:
    if fn := part.function_call:
        # Map function names to API endpoints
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
            headers={"apikey": API_KEY},
            json=dict(fn.args),
        )

        # Send result back to Gemini
        response = chat.send_message(
            genai.protos.Content(
                parts=[genai.protos.Part(
                    function_response=genai.protos.FunctionResponse(
                        name=fn.name,
                        response={"result": result.json()},
                    )
                )]
            )
        )
        print(response.text)
```

## Node.js Example

```typescript
import { GoogleGenerativeAI } from "@google/generative-ai";
import declarations from "./function-declarations.json";

const API_KEY = "svm...";
const genAI = new GoogleGenerativeAI("YOUR_GEMINI_API_KEY");

const model = genAI.getGenerativeModel({
  model: "gemini-2.0-flash",
  tools: [{ functionDeclarations: declarations }],
});

const chat = model.startChat();
const result = await chat.sendMessage("Validate tax ID 12-3456789 for the US");

const call = result.response.functionCalls()?.[0];
if (call) {
  const endpoints: Record<string, string> = {
    validate_address: "/api/address/validate",
    validate_tax_id: "/api/tax/validate",
    validate_bank_account: "/api/bank/validate",
    lookup_business: "/api/businessregistration/lookup",
    check_sanctions: "/api/prohibited/lookup",
    check_directors: "/api/disqualifieddirectors/validate",
  };

  const apiResult = await fetch(
    `https://api.smartvmapi.com${endpoints[call.name]}`,
    {
      method: "POST",
      headers: { "apikey": API_KEY, "Content-Type": "application/json" },
      body: JSON.stringify(call.args),
    },
  );

  const response = await chat.sendMessage([{
    functionResponse: { name: call.name, response: await apiResult.json() },
  }]);
  console.log(response.response.text());
}
```

## Files

| File | Purpose |
|------|---------|
| `function-declarations.json` | Gemini-format function declarations (6 tools) |

## Getting an API Key

1. Sign up at [portal.smartvmapi.com](https://portal.smartvmapi.com/auth/register)
2. Navigate to Dashboard > API Keys
3. Copy your API key (starts with `svm`)
