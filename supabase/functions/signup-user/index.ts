import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const emailPattern = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;
const allowedLanguages = new Set(["en", "ur", "roman_ur"]);

function jsonResponse(body: Record<string, unknown>, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...corsHeaders,
      "Content-Type": "application/json",
    },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed." }, 405);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceRoleKey) {
    return jsonResponse(
      { error: "Auth service is not configured on the server." },
      500,
    );
  }

  let payload: Record<string, unknown>;
  try {
    payload = (await req.json()) as Record<string, unknown>;
  } catch {
    return jsonResponse({ error: "Invalid request payload." }, 400);
  }

  const displayName = String(payload.display_name ?? "").trim();
  const email = String(payload.email ?? "").trim().toLowerCase();
  const password = String(payload.password ?? "");
  const rawLang = String(payload.preferred_language ?? "en").trim();
  const preferredLanguage = allowedLanguages.has(rawLang) ? rawLang : "en";

  if (!displayName || displayName.length > 120) {
    return jsonResponse(
      { error: "Display name must be between 1 and 120 characters." },
      400,
    );
  }
  if (!emailPattern.test(email)) {
    return jsonResponse({ error: "Enter a valid email address." }, 400);
  }
  if (password.length < 8) {
    return jsonResponse(
      { error: "Password must be at least 8 characters." },
      400,
    );
  }

  try {
    const adminResp = await fetch(`${supabaseUrl}/auth/v1/admin/users`, {
      method: "POST",
      headers: {
        apikey: serviceRoleKey,
        Authorization: `Bearer ${serviceRoleKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        email,
        password,
        email_confirm: true,
        user_metadata: {
          display_name: displayName,
          preferred_language: preferredLanguage,
        },
      }),
    });

    const result = await adminResp.json().catch(() => ({}));

    if (!adminResp.ok) {
      const msg = String(
        result.msg ?? result.error_description ?? result.message ?? "",
      );
      const lower = msg.toLowerCase();
      if (
        lower.includes("already") ||
        lower.includes("registered") ||
        lower.includes("exists") ||
        result.error_code === "email_exists"
      ) {
        return jsonResponse(
          {
            error:
              "An account with this email already exists. Try signing in instead.",
          },
          409,
        );
      }
      return jsonResponse(
        { error: msg || "Registration could not be completed. Please try again." },
        adminResp.status >= 400 && adminResp.status < 500
          ? adminResp.status
          : 500,
      );
    }

    return jsonResponse(
      {
        id: result.id,
        email: result.email,
        created: true,
      },
      201,
    );
  } catch {
    return jsonResponse(
      { error: "Unable to complete registration right now. Please try again." },
      502,
    );
  }
});
