import assert from "node:assert/strict";
import { test } from "node:test";
import { exampleModels } from "./models.ts";

test("both agents use the selected model and provider", () => {
  // These clients only construct requests. No credentials or network are needed.
  Object.assign(process.env, {
    OPENAI_API_KEY: "test",
    ANTHROPIC_API_KEY: "test",
    GOOGLE_API_KEY: "test",
    MINIMAX_API_KEY: "test",
    GOOGLE_VERTEX_PROJECT: "test-project",
    GOOGLE_VERTEX_LOCATION: "us-central1",
  });
  delete process.env.OPENAI_BASE_URL;
  delete process.env.COPILOTKIT_OPENAI_API;
  const cases = [
    ["openai", "gpt-5-mini", "openai.responses"],
    ["anthropic", "claude-sonnet-4-5", "anthropic.messages"],
    ["google", "gemini-3.8-flash", "google.generative-ai"],
    ["gemini", "gemini-3.8-flash", "google.generative-ai"],
    ["GOOGLE-GEMINI", "gemini-3.8-flash", "google.generative-ai"],
    ["minimax", "MiniMax-M3", "minimax.chat"],
    ["vertex", "gemini-3.8-flash", "google.vertex.chat"],
  ];
  for (const [prefix, id, provider] of cases) {
    const { chat, document } = exampleModels(`${prefix}:${id}`);
    assert.equal(chat.model, id);
    assert.equal(document.modelId, id);
    assert.equal(document.provider, provider);
  }

  process.env.OPENAI_BASE_URL = "http://localhost:11434/v1";
  const proxy = exampleModels("openai/vendor/model:tag");
  assert.equal(proxy.chat.model, "vendor/model:tag");
  assert.equal(proxy.document.modelId, "vendor/model:tag");
  assert.equal(proxy.document.provider, "openai.chat");

  process.env.OPENAI_BASE_URL = "https://deployment.openai.azure.com/openai/v1";
  assert.equal(
    exampleModels("openai:deployment").document.provider,
    "openai.responses",
  );
  process.env.COPILOTKIT_OPENAI_API = "chat";
  assert.equal(
    exampleModels("openai:deployment").document.provider,
    "openai.chat",
  );
});

test("reports invalid model specifications", () => {
  for (const spec of ["openai", "google:", "unknown:model"]) {
    assert.throws(() => exampleModels(spec), /COPILOTKIT_MODEL/);
  }
});
