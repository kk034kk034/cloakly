import {
  chatCompletionPayload,
  DEFAULT_OPENAI_CHAT_MODEL,
  resolveOpenAiChatModel,
  RETIRING_OPENAI_CHAT_MODELS,
} from "./openai.ts";

function assertEquals(actual: unknown, expected: unknown): void {
  const left = JSON.stringify(actual);
  const right = JSON.stringify(expected);
  if (left !== right) {
    throw new Error(`Expected ${right}, got ${left}`);
  }
}

Deno.test("retiring GPT-4o and GPT-4.1 chat IDs resolve to gpt-6-luna", () => {
  assertEquals(DEFAULT_OPENAI_CHAT_MODEL, "gpt-6-luna");
  for (const model of RETIRING_OPENAI_CHAT_MODELS) {
    assertEquals(resolveOpenAiChatModel(model), "gpt-6-luna");
  }
  assertEquals(resolveOpenAiChatModel(""), "gpt-6-luna");
  assertEquals(resolveOpenAiChatModel("  gpt-4o  "), "gpt-6-luna");
});

Deno.test("speech models are not remapped to gpt-6-luna", () => {
  assertEquals(
    resolveOpenAiChatModel("gpt-4o-mini-transcribe"),
    "gpt-4o-mini-transcribe",
  );
  assertEquals(
    resolveOpenAiChatModel("gpt-4o-transcribe-diarize"),
    "gpt-4o-transcribe-diarize",
  );
});

Deno.test("chat payload uses gpt-6-luna with reasoning_effort none", () => {
  const previous = Deno.env.get("OPENAI_CHAT_MODEL");
  Deno.env.delete("OPENAI_CHAT_MODEL");
  try {
    const payload = chatCompletionPayload({
      system: "sys",
      user: "hello",
      temperature: 0.2,
      jsonObject: true,
      maxTokens: 500,
    });
    assertEquals(payload.model, "gpt-6-luna");
    assertEquals(payload.reasoning_effort, "none");
    assertEquals(payload.temperature, 0.2);
    assertEquals(payload.max_completion_tokens, 500);
    assertEquals("max_tokens" in payload, false);
    assertEquals(payload.response_format, { type: "json_object" });
  } finally {
    if (previous === undefined) Deno.env.delete("OPENAI_CHAT_MODEL");
    else Deno.env.set("OPENAI_CHAT_MODEL", previous);
  }
});

Deno.test("OPENAI_CHAT_MODEL retiring override still sends gpt-6-luna", () => {
  const previous = Deno.env.get("OPENAI_CHAT_MODEL");
  Deno.env.set("OPENAI_CHAT_MODEL", "gpt-4.1-mini");
  try {
    const payload = chatCompletionPayload({ system: "sys", user: "hello" });
    assertEquals(payload.model, "gpt-6-luna");
    assertEquals(payload.reasoning_effort, "none");
  } finally {
    if (previous === undefined) Deno.env.delete("OPENAI_CHAT_MODEL");
    else Deno.env.set("OPENAI_CHAT_MODEL", previous);
  }
});
