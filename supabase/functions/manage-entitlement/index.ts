import { createClient } from "npm:@supabase/supabase-js@2";
import {
  isValidIsoDate,
  isValidProviderReference,
  isValidUserId,
} from "./validation.ts";
import { readJsonBody, RequestBodyTooLargeError } from "./request_body.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

type EntitlementSource = "manual" | "app_store" | "play_store" | "stripe";

function respond(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), { status, headers: corsHeaders });
}

function readDefaultKey(variable: string): string | null {
  const raw = Deno.env.get(variable);
  if (!raw) return null;
  try {
    const keys = JSON.parse(raw) as Record<string, unknown>;
    return typeof keys.default === "string" ? keys.default : null;
  } catch {
    return null;
  }
}

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (request.method !== "POST") {
    return respond(405, { success: false, code: "method_not_allowed" });
  }

  const authorization = request.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) {
    return respond(401, { success: false, code: "missing_session" });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const anonKey = readDefaultKey("SUPABASE_PUBLISHABLE_KEYS") ??
      Deno.env.get("SUPABASE_ANON_KEY");
    const serviceRoleKey = readDefaultKey("SUPABASE_SECRET_KEYS") ??
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

    if (!supabaseUrl || !anonKey || !serviceRoleKey) {
      console.error("Entitlement function is missing server configuration.");
      return respond(500, { success: false, code: "server_not_configured" });
    }

    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { autoRefreshToken: false, persistSession: false },
    });
    const { data, error } = await userClient.auth.getUser();
    if (error || !data.user) {
      return respond(401, { success: false, code: "invalid_session" });
    }

    // app_metadata is server-managed; never authorize from user_metadata.
    if (data.user.app_metadata?.role !== "admin") {
      return respond(403, { success: false, code: "forbidden" });
    }

    const body = await readJsonBody(request);
    const action = body.action;
    const userId = body.user_id;
    if (
      !isValidUserId(userId)
    ) {
      return respond(400, { success: false, code: "invalid_user_id" });
    }

    const adminClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    if (action === "revoke") {
      const { data: updated, error: updateError } = await adminClient
        .from("user_entitlements")
        .update({ status: "revoked", updated_at: new Date().toISOString() })
        .eq("user_id", userId)
        .select("user_id,status")
        .maybeSingle();

      if (updateError) {
        console.error("Entitlement revocation failed:", updateError.message);
        return respond(500, { success: false, code: "operation_failed" });
      }
      if (!updated) {
        return respond(404, { success: false, code: "entitlement_not_found" });
      }
      return respond(200, { success: true, entitlement: updated });
    }

    if (action !== "grant" && action !== "renew") {
      return respond(400, { success: false, code: "invalid_action" });
    }

    const source = body.source ?? "manual";
    const validSources: EntitlementSource[] = [
      "manual",
      "app_store",
      "play_store",
      "stripe",
    ];
    if (
      typeof source !== "string" ||
      !validSources.includes(source as EntitlementSource)
    ) {
      return respond(400, { success: false, code: "invalid_source" });
    }

    if (action === "renew") {
      if (
        !isValidIsoDate(body.expires_at) ||
        Date.parse(body.expires_at) <= Date.now()
      ) {
        return respond(400, { success: false, code: "invalid_period" });
      }

      const { data: current, error: readError } = await adminClient
        .from("user_entitlements")
        .select("starts_at,source,provider_reference")
        .eq("user_id", userId)
        .maybeSingle();

      if (readError) {
        console.error("Entitlement lookup failed:", readError.message);
        return respond(500, { success: false, code: "operation_failed" });
      }
      if (!current) {
        return respond(404, { success: false, code: "entitlement_not_found" });
      }
      if (Date.parse(body.expires_at) <= Date.parse(current.starts_at)) {
        return respond(400, { success: false, code: "invalid_period" });
      }

      const renewalSource = body.source ?? current.source;
      const renewalReference = body.provider_reference ??
        current.provider_reference;
      if (
        typeof renewalSource !== "string" ||
        !validSources.includes(renewalSource as EntitlementSource)
      ) {
        return respond(400, { success: false, code: "invalid_source" });
      }
      if (
        renewalReference !== null &&
        !isValidProviderReference(renewalReference)
      ) {
        return respond(400, {
          success: false,
          code: "invalid_provider_reference",
        });
      }

      const { data: entitlement, error: updateError } = await adminClient
        .from("user_entitlements")
        .update({
          status: "active",
          expires_at: body.expires_at,
          source: renewalSource,
          provider_reference: renewalReference,
          updated_at: new Date().toISOString(),
        })
        .eq("user_id", userId)
        .select("user_id,plan_code,status,starts_at,expires_at,source")
        .single();

      if (updateError) {
        console.error("Entitlement renewal failed:", updateError.message);
        return respond(500, { success: false, code: "operation_failed" });
      }
      return respond(200, { success: true, entitlement });
    }

    const startsAt = body.starts_at ?? new Date().toISOString();
    const expiresAt = body.expires_at ?? null;
    if (
      !isValidIsoDate(startsAt) ||
      (expiresAt !== null && !isValidIsoDate(expiresAt)) ||
      (expiresAt !== null && Date.parse(expiresAt) <= Date.parse(startsAt))
    ) {
      return respond(400, { success: false, code: "invalid_period" });
    }

    const providerReference = body.provider_reference ?? null;
    if (
      providerReference !== null &&
      !isValidProviderReference(providerReference)
    ) {
      return respond(400, {
        success: false,
        code: "invalid_provider_reference",
      });
    }

    const { data: entitlement, error: upsertError } = await adminClient
      .from("user_entitlements")
      .upsert({
        user_id: userId,
        plan_code: "professional",
        status: "active",
        starts_at: startsAt,
        expires_at: expiresAt,
        source,
        provider_reference: providerReference,
        updated_at: new Date().toISOString(),
      }, { onConflict: "user_id" })
      .select("user_id,plan_code,status,starts_at,expires_at,source")
      .single();

    if (upsertError) {
      console.error("Entitlement grant failed:", upsertError.message);
      return respond(500, { success: false, code: "operation_failed" });
    }
    return respond(200, { success: true, entitlement });
  } catch (error) {
    if (error instanceof RequestBodyTooLargeError) {
      return respond(413, { success: false, code: "request_too_large" });
    }
    console.error("Entitlement request failed:", error);
    return respond(400, { success: false, code: "invalid_request" });
  }
});
