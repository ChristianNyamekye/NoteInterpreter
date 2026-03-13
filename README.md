# NoteInterpreter

iOS app that classifies natural-language sentences and extracts structured entities using an LLM API. Simulates a component of a memory-support application for elderly users.

## LLM Provider

**OpenAI gpt-4o-mini** (default). Anthropic Claude Sonnet also supported.

OpenAI was chosen as the default because gpt-4o-mini returns reliable JSON with minimal prompt engineering, has low latency, and is cost-effective for structured extraction tasks. The app supports provider switching at runtime — no code change required to use Anthropic instead.

## Architecture

```
NoteInterpreter/
├── NoteInterpreterApp.swift        @main entry point, SwiftData container
├── Extraction.swift                @Model — persisted to SQLite via SwiftData
├── ExtractionResult.swift          Codable struct matching required JSON schema
├── APIClients.swift                OpenAI + Anthropic HTTP clients (URLSession, async/await)
├── ExtractionService.swift         System prompt, LLM dispatch, JSON parsing
├── ContentView.swift               TabView root (2 tabs)
├── ExtractionView.swift            Tab 1 — sentence input, extraction, result display
├── SavedExtractionsView.swift      Tab 2 — history list, swipe-to-delete
└── SettingsSheet.swift             API key + provider config (sheet)
```

**Persistence:** SwiftData backed by SQLite. Configured via `.modelContainer(for: Extraction.self)` on WindowGroup. Extractions persist across app restarts.

**Networking:** URLSession with async/await. No third-party dependencies.

**State management:** `@AppStorage` for settings (API key, provider). `@Query` for fetching persisted extractions. `@State` for local view state.

## Extraction Prompt

```
You are a structured data extraction system. Given a sentence, classify it and extract entities.

Classification rules:
- "object_location": someone placed, put, left, or stored an object at a location
- "medication_intake": someone took, had, or consumed medication
- "unknown": neither of the above applies

Disambiguation:
- If the sentence describes consuming or administering medication into the body, classify as
  "medication_intake" even if a body location is mentioned (e.g. "I placed the aspirin under
  my tongue" → medication_intake).
- If the sentence describes storing or leaving an item somewhere for later retrieval, classify
  as "object_location" even if the item is medication (e.g. "I left my pills on the counter"
  → object_location).

Extraction rules:
- Extract ONLY exact text that appears in the original sentence. No inference or paraphrasing.
- Fields that do not apply MUST be null.
- object: the physical item mentioned (for object_location only)
- location: where it was placed (for object_location only)
- medication: the medication name or description (for medication_intake only)
- time_expression: when it was taken (for medication_intake only)

Respond with ONLY valid JSON matching this exact schema — no markdown, no explanation:
{"event_type":"...","entities":{"object":...,"location":...,"medication":...,"time_expression":...}}
```

## Functions and Views

### Core Logic

| Function | Purpose |
|----------|---------|
| `ExtractionService.extract(sentence:apiKey:provider:)` | Splits compound sentences via LLM, extracts each clause independently, returns `[ExtractionResult]` |
| `ExtractionService.splitSentence(_:apiKey:provider:)` | Sends sentence to LLM to split compound events into separate clauses (one per line) |
| `ExtractionService.extractSingle(sentence:apiKey:provider:)` | Sends a single clause to the LLM with the extraction prompt, returns one `ExtractionResult` |
| `ExtractionService.parseResult(from:)` | Strips markdown fencing, decodes JSON, validates against allowed event types |
| `OpenAIClient.chat(messages:model:maxTokens:)` | POST to `/v1/chat/completions` with Bearer auth |
| `AnthropicClient.chat(messages:system:model:maxTokens:)` | POST to `/v1/messages` with x-api-key auth, top-level system prompt |

### Data Models

| Model | Purpose |
|-------|---------|
| `Extraction` | SwiftData `@Model` class. Fields: inputSentence, eventType, objectEntity, locationEntity, medicationEntity, timeExpression, createdAt |
| `ExtractionResult` | Codable struct matching the required output JSON schema. Intermediate type used before creating the persisted `Extraction` |

### Views

| View | Purpose |
|------|---------|
| `ExtractionView` | Tab 1. Text input, Extract button, loading state, formatted result card with color-coded event type and entity breakdown |
| `SavedExtractionsView` | Tab 2. Lists all saved extractions (newest first) via `@Query`. Swipe-to-delete with explicit `modelContext.save()` |
| `SettingsSheet` | API key entry (SecureField), provider picker (OpenAI/Anthropic). Presented as sheet from gear icon |
| `ContentView` | Root TabView with two tabs |

## Setup Instructions

1. Open `NoteInterpreter.xcodeproj` in Xcode
2. Select a simulator (e.g. iPhone 17 Pro) and press Cmd+R
3. On the Extract tab, tap the **gear icon** (top-right)
4. Replace the placeholder `API-KEY` with your actual API key
5. Select provider: OpenAI or Anthropic
6. Tap **Done**

**OpenAI keys** start with `sk-`. **Anthropic keys** start with `sk-ant-`.

## Edge Case Handling

### Ambiguous Sentences
Sentences like "I left the medicine on the counter" are ambiguous — is the user storing an item or taking medication? The system prompt includes intent-based disambiguation rules:
- **Consuming/administering** medication into the body → `medication_intake` (even if a body location is mentioned)
- **Storing/leaving** an item for later retrieval → `object_location` (even if the item is medication)

### Compound Sentences
Input like "I put my keys on the table and took my pills" contains two distinct events. The app handles this with a two-step LLM pipeline:
1. **Split step:** A separate LLM call splits the input into individual clauses (one per line)
2. **Extract step:** Each clause is extracted independently, producing multiple `ExtractionResult` objects
3. Each result is saved as a separate `Extraction` record in SwiftData

This approach is more robust than regex splitting — it correctly handles phrases like "blood pressure and cholesterol medication" without false splits.

## Known Limitations

- **Non-English input** may produce inconsistent classifications. The prompt is English-only.
- **Markdown fencing** — some LLMs wrap JSON in ``` blocks. The parser strips this automatically.
- **Network errors** are surfaced as user-facing alerts. No retry logic is implemented.
- **Compound splitting** adds one extra LLM call per extraction. For single-event sentences, this is negligible overhead.
