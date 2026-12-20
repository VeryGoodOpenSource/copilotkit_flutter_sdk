import { createAnthropic } from "@ai-sdk/anthropic";
import { createGoogleGenerativeAI } from "@ai-sdk/google";
import { createVertex } from "@ai-sdk/google-vertex";
import { createOpenAI } from "@ai-sdk/openai";
import { anthropicText } from "@tanstack/ai-anthropic";
import { geminiText } from "@tanstack/ai-gemini";
import { openaiText } from "@tanstack/ai-openai";
import { openaiCompatibleText } from "@tanstack/ai-openai/compatible";
import { vertexText } from "@tanstack/ai-vertex";

function useChatCompletions(baseURL: string | undefined): boolean {
  const api = process.env.COPILOTKIT_OPENAI_API?.trim().toLowerCase();
  if (api === "chat" || api === "responses") return api === "chat";
  if (api) throw new Error("COPILOTKIT_OPENAI_API must be chat or responses.");
  if (!baseURL) return false;
  const host = new URL(baseURL).hostname;
  const responsesHosts = [
    "api.openai.com",
    "openai.azure.com",
    "services.ai.azure.com",
    "cognitiveservices.azure.com",
    "azure-api.net",
  ];
  return !responsesHosts.some(
    (domain) => host === domain || host.endsWith(`.${domain}`),
  );
}

/** Build both clients from the same provider, model id and endpoint. */
export function exampleModels(spec: string) {
  const match = /^([^:/]+)[:/](.+)$/.exec(spec.trim());
  const id = match?.[2]?.trim();
  if (!match || !id)
    throw new Error("COPILOTKIT_MODEL must be provider:model.");
  // The adapter types list known models. The example accepts provider-defined
  // ids as well, including new releases and deployment-specific names.
  switch (match[1].toLowerCase()) {
    case "openai": {
      const baseURL = process.env.OPENAI_BASE_URL || undefined;
      const client = createOpenAI({ baseURL });
      if (useChatCompletions(baseURL)) {
        return {
          chat: openaiCompatibleText(id, {
            name: "openai",
            baseURL: baseURL ?? "https://api.openai.com/v1",
            apiKey: process.env.OPENAI_API_KEY!,
          }),
          document: client.chat(id),
        };
      }
      return {
        chat: openaiText(id as Parameters<typeof openaiText>[0], { baseURL }),
        document: client.responses(id),
      };
    }
    case "anthropic": {
      const baseURL = process.env.ANTHROPIC_BASE_URL;
      return {
        chat: anthropicText(id as Parameters<typeof anthropicText>[0], {
          baseURL: baseURL?.replace(/\/v1\/?$/, ""),
        }),
        document: createAnthropic({ baseURL })(id),
      };
    }
    case "google":
    case "google-gemini":
    case "gemini": {
      const baseURL = process.env.GOOGLE_GENERATIVE_AI_BASE_URL;
      return {
        chat: geminiText(
          id as Parameters<typeof geminiText>[0],
          baseURL ? { baseURL, apiVersion: "" } : {},
        ),
        document: createGoogleGenerativeAI({
          apiKey: process.env.GOOGLE_API_KEY,
          baseURL,
        })(id),
      };
    }
    case "minimax": {
      const options = {
        name: "minimax",
        baseURL: process.env.MINIMAX_BASE_URL || "https://api.minimax.io/v1",
        apiKey: process.env.MINIMAX_API_KEY!,
      };
      return {
        chat: openaiCompatibleText(id, options),
        document: createOpenAI(options).chat(id),
      };
    }
    case "vertex": {
      const options = {
        project:
          process.env.GOOGLE_VERTEX_PROJECT ?? process.env.GOOGLE_CLOUD_PROJECT,
        location:
          process.env.GOOGLE_VERTEX_LOCATION ??
          process.env.GOOGLE_CLOUD_LOCATION,
      };
      return {
        chat: vertexText(id as Parameters<typeof vertexText>[0], options),
        document: createVertex(options)(id),
      };
    }
    default:
      throw new Error(`Unsupported provider in COPILOTKIT_MODEL: ${match[1]}`);
  }
}
