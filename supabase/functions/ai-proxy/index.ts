import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

type AiProvider = "gemini" | "openai" | "anthropic";
type AiOperation = "decisions" | "generate_content" | "chat";

interface ProxyRequestBody {
  provider?: string;
  operation?: string;
  model?: string;
  payload?: Record<string, unknown>;
}

interface KeyCandidate {
  id: number | null;
  label: string;
  api_key: string;
}

const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const VALID_PROVIDERS = new Set<AiProvider>(["gemini", "openai", "anthropic"]);
const VALID_OPERATIONS = new Set<AiOperation>([
  "decisions",
  "generate_content",
  "chat",
]);
const SAFE_MODEL_REGEX = /^[a-zA-Z0-9._:/-]{1,120}$/;

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...CORS_HEADERS,
      "Content-Type": "application/json",
    },
  });
}

function buildUpstreamRequest(
  provider: AiProvider,
  operation: AiOperation,
  model: string,
  apiKey: string,
): { url: string; headers: Record<string, string> } {
  if (provider === "gemini") {
    const url =
      operation === "decisions"
        ? "https://generativelanguage.googleapis.com/v1beta/decisions"
        : `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;
    return {
      url,
      headers: {
        "Content-Type": "application/json",
        "x-goog-api-key": apiKey,
      },
    };
  }

  if (provider === "openai") {
    return {
      url: "https://api.openai.com/v1/chat/completions",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${apiKey}`,
      },
    };
  }

  return {
    url: "https://api.anthropic.com/v1/messages",
    headers: {
      "Content-Type": "application/json",
      "x-api-key": apiKey,
      "anthropic-version": "2023-06-01",
    },
  };
}

function extractUpstreamErrorMessage(rawBody: string): string {
  try {
    const parsed = JSON.parse(rawBody);
    if (parsed && typeof parsed === "object") {
      const err = (parsed as Record<string, unknown>).error;
      if (typeof err === "string" && err.trim().length > 0) {
        return err.trim();
      }
      if (err && typeof err === "object") {
        const msg = (err as Record<string, unknown>).message;
        if (typeof msg === "string" && msg.trim().length > 0) {
          return msg.trim();
        }
      }
      const msg = (parsed as Record<string, unknown>).message;
      if (typeof msg === "string" && msg.trim().length > 0) {
        return msg.trim();
      }
    }
  } catch {
    // Fallback to raw text snippet.
  }
  return rawBody.trim().slice(0, 300);
}

function shouldDisableKey(status: number, errorMessage: string): boolean {
  if (status === 401) return true;
  if (status === 403) {
    const lower = errorMessage.toLowerCase();
    return (
      lower.includes("api key") ||
      lower.includes("api_key") ||
      lower.includes("invalid") ||
      lower.includes("expired") ||
      lower.includes("revoked") ||
      lower.includes("disabled") ||
      lower.includes("suspended") ||
      lower.includes("permission")
    );
  }
  return false;
}

function isFailoverStatus(status: number): boolean {
  return status === 401 || status === 403 || status === 429;
}

function envFallbackKeyFor(provider: AiProvider): string | null {
  const envName =
    provider === "gemini"
      ? "GEMINI_API_KEY"
      : provider === "openai"
        ? "OPENAI_API_KEY"
        : "ANTHROPIC_API_KEY";
  const value = Deno.env.get(envName)?.trim();
  return value && value.length > 0 ? value : null;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: CORS_HEADERS });
  }

  if (req.method !== "POST") {
    return jsonResponse({ error: { message: "Method not allowed." } }, 405);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  if (!supabaseUrl || !serviceRoleKey) {
    return jsonResponse(
      { error: { message: "Server proxy is not configured." } },
      500,
    );
  }

  const authHeader = req.headers.get("Authorization") ?? "";
  const token = authHeader.startsWith("Bearer ")
    ? authHeader.slice("Bearer ".length).trim()
    : "";
  if (!token) {
    return jsonResponse(
      { error: { message: "Missing Supabase user authorization token." } },
      401,
    );
  }

  const supabaseAdmin = createClient(supabaseUrl, serviceRoleKey, {
    auth: {
      persistSession: false,
      autoRefreshToken: false,
    },
  });

  const {
    data: { user },
    error: authError,
  } = await supabaseAdmin.auth.getUser(token);
  if (authError || !user) {
    return jsonResponse(
      { error: { message: "Invalid or expired user session." } },
      401,
    );
  }

  let body: ProxyRequestBody;
  try {
    body = (await req.json()) as ProxyRequestBody;
  } catch {
    return jsonResponse(
      { error: { message: "Invalid JSON request body." } },
      400,
    );
  }

  const provider = (body.provider ?? "gemini").trim().toLowerCase() as AiProvider;
  const operation = (body.operation ?? "decisions").trim().toLowerCase() as AiOperation;
  const model = (body.model ?? "gemini-decision-1").trim();
  const payload = body.payload;

  if (!VALID_PROVIDERS.has(provider)) {
    return jsonResponse(
      { error: { message: `Unsupported provider "${provider}".` } },
      400,
    );
  }
  if (!VALID_OPERATIONS.has(operation)) {
    return jsonResponse(
      { error: { message: `Unsupported operation "${operation}".` } },
      400,
    );
  }
  if (!SAFE_MODEL_REGEX.test(model)) {
    return jsonResponse(
      { error: { message: "Invalid model identifier." } },
      400,
    );
  }
  if (!payload || typeof payload !== "object" || Array.isArray(payload)) {
    return jsonResponse(
      { error: { message: "Request payload must be a JSON object." } },
      400,
    );
  }

  // Load all active keys for this provider ordered by priority (lowest first).
  const { data: rows, error: keyQueryError } = await supabaseAdmin
    .from("ai_provider_keys")
    .select("id, label, api_key")
    .eq("provider", provider)
    .eq("is_active", true)
    .order("priority", { ascending: true })
    .order("id", { ascending: true });

  if (keyQueryError) {
    console.error("Failed to query ai_provider_keys:", keyQueryError.message);
    return jsonResponse(
      { error: { message: "Could not load server API keys." } },
      500,
    );
  }

  const candidates: KeyCandidate[] = (rows ?? [])
    .filter((r) => typeof r.api_key === "string" && r.api_key.trim().length > 0)
    .map((r) => ({
      id: typeof r.id === "number" ? r.id : null,
      label: typeof r.label === "string" ? r.label : "unnamed",
      api_key: r.api_key.trim(),
    }));

  if (candidates.length === 0) {
    const envFallback = envFallbackKeyFor(provider);
    if (envFallback) {
      candidates.push({
        id: null,
        label: "env_fallback",
        api_key: envFallback,
      });
    }
  }

  if (candidates.length === 0) {
    return jsonResponse(
      {
        error: {
          message: `No active ${provider} API keys configured on the server.`,
        },
      },
      503,
    );
  }

  const serializedPayload = JSON.stringify(payload);
  let lastStatus = 502;
  let lastRawBody = JSON.stringify({
    error: { message: `All active ${provider} API keys failed.` },
  });

  for (const candidate of candidates) {
    const upstream = buildUpstreamRequest(
      provider,
      operation,
      model,
      candidate.api_key,
    );

    let upstreamResponse: Response;
    try {
      upstreamResponse = await fetch(upstream.url, {
        method: "POST",
        headers: upstream.headers,
        body: serializedPayload,
      });
    } catch (fetchErr) {
      console.error(
        `Upstream fetch error for ${provider}/${candidate.label}:`,
        fetchErr,
      );
      return jsonResponse(
        {
          error: {
            message: `Could not reach upstream ${provider} API.`,
          },
        },
        502,
      );
    }

    const responseText = await upstreamResponse.text();

    if (upstreamResponse.ok) {
      if (candidate.id !== null) {
        try {
          await supabaseAdmin.rpc("record_ai_provider_key_usage", {
            p_key_id: candidate.id,
          });
        } catch (rpcErr) {
          console.error("Usage telemetry error:", rpcErr);
        }
      }

      return new Response(responseText, {
        status: upstreamResponse.status,
        headers: {
          ...CORS_HEADERS,
          "Content-Type":
            upstreamResponse.headers.get("Content-Type") ?? "application/json",
        },
      });
    }

    const errMessage = extractUpstreamErrorMessage(responseText);
    lastStatus = upstreamResponse.status;
    lastRawBody = responseText;

    if (isFailoverStatus(upstreamResponse.status)) {
      const disable = shouldDisableKey(upstreamResponse.status, errMessage);
      if (candidate.id !== null) {
        try {
          await supabaseAdmin.rpc("record_ai_provider_key_error", {
            p_key_id: candidate.id,
            p_status: upstreamResponse.status,
            p_message: errMessage,
            p_disable: disable,
          });
        } catch (rpcErr) {
          console.error("Error telemetry failed:", rpcErr);
        }
      }
      // Automatically try the next active key in priority order.
      continue;
    }

    // Non-key error (e.g. 400 malformed payload or 5xx): return immediately.
    return new Response(responseText, {
      status: upstreamResponse.status,
      headers: {
        ...CORS_HEADERS,
        "Content-Type":
          upstreamResponse.headers.get("Content-Type") ?? "application/json",
      },
    });
  }

  return new Response(lastRawBody, {
    status: lastStatus,
    headers: {
      ...CORS_HEADERS,
      "Content-Type": "application/json",
    },
  });
});
