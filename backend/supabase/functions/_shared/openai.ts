import { HttpError, requiredEnv } from "./http.ts";

type CompletionOptions = {
  system: string;
  user: string;
  temperature?: number;
  jsonObject?: boolean;
  maxTokens?: number;
};

export type CompletionResult = {
  content: string;
  usage: { model: string; inputTokens: number; outputTokens: number };
};

export const DEFAULT_OPENAI_CHAT_MODEL = "gpt-6-luna";

/** Chat Completions IDs that OpenAI retires on 2027-01-14. Speech models are excluded. */
export const RETIRING_OPENAI_CHAT_MODELS = new Set([
  "gpt-4o",
  "gpt-4o-2024-08-06",
  "gpt-4o-2024-11-20",
  "gpt-4o-mini",
  "gpt-4o-mini-2024-07-18",
  "gpt-4.1",
  "gpt-4.1-2025-04-14",
  "gpt-4.1-mini",
  "gpt-4.1-mini-2025-04-14",
]);

export function resolveOpenAiChatModel(
  model: string | undefined | null,
): string {
  const trimmed = model?.trim() ?? "";
  if (!trimmed || RETIRING_OPENAI_CHAT_MODELS.has(trimmed)) {
    return DEFAULT_OPENAI_CHAT_MODEL;
  }
  return trimmed;
}

export function chatCompletionPayload(
  options: CompletionOptions,
): Record<string, unknown> {
  const model = resolveOpenAiChatModel(Deno.env.get("OPENAI_CHAT_MODEL"));
  return {
    model,
    temperature: options.temperature ?? 0.3,
    // gpt-6-luna defaults to reasoning effort medium, which rejects temperature.
    // none keeps GPT-4.x-compatible temperature, JSON outputs, and latency.
    ...(model === DEFAULT_OPENAI_CHAT_MODEL
      ? { reasoning_effort: "none" }
      : {}),
    messages: [
      { role: "system", content: options.system },
      { role: "user", content: options.user },
    ],
    ...(options.jsonObject ? { response_format: { type: "json_object" } } : {}),
    ...(options.maxTokens ? { max_completion_tokens: options.maxTokens } : {}),
  };
}

export async function complete(
  options: CompletionOptions,
): Promise<CompletionResult> {
  const payload = chatCompletionPayload(options);
  const model = typeof payload.model === "string"
    ? payload.model
    : DEFAULT_OPENAI_CHAT_MODEL;
  const response = await fetch("https://api.openai.com/v1/chat/completions", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${requiredEnv("OPENAI_API_KEY")}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(payload),
  });
  if (!response.ok) {
    console.error(
      "OpenAI request failed",
      response.status,
      await response.text(),
    );
    throw new HttpError(502, "AI_PROVIDER_FAILED");
  }
  const data = await response.json();
  const content = data?.choices?.[0]?.message?.content;
  if (typeof content !== "string" || content.trim() === "") {
    throw new HttpError(502, "AI_PROVIDER_EMPTY_RESPONSE");
  }
  return {
    content: content.trim(),
    usage: {
      model: typeof data?.model === "string" ? data.model : model,
      inputTokens: Number(data?.usage?.prompt_tokens) || 0,
      outputTokens: Number(data?.usage?.completion_tokens) || 0,
    },
  };
}

export function clipped(value: unknown, max: number): string {
  return typeof value === "string" ? value.trim().slice(0, max) : "";
}

export function transcriptText(value: unknown, maxLines = 400): string {
  if (!Array.isArray(value)) return "";
  return value.slice(-maxLines).map((item) => {
    const speaker = clipped(item?.speaker, 80) || "未知";
    const text = clipped(item?.text, 4000);
    const startMs = Number.isFinite(item?.startMs) ? Number(item.startMs) : 0;
    const minutes = Math.floor(startMs / 60000).toString().padStart(2, "0");
    const seconds = Math.floor(startMs / 1000 % 60).toString().padStart(2, "0");
    return `[${minutes}:${seconds}] ${speaker}：${text}`;
  }).filter((line) => !line.endsWith("：")).join("\n");
}
