
import "@supabase/functions-js/edge-runtime.d.ts";
import { withSupabase } from "@supabase/server";

const FIREBASE_PROJECT_ID = "phuthi-e67a3";
const GOOGLE_TOKEN_URL = "https://oauth2.googleapis.com/token";

const FCM_SCOPE =
  "https://www.googleapis.com/auth/firebase.messaging";

// Compare private secrets without an early exit.
function constantTimeEquals(
  a: string,
  b: string,
): boolean {
  const aBytes = new TextEncoder().encode(a);
  const bBytes = new TextEncoder().encode(b);

  let difference = aBytes.length ^ bBytes.length;
  const length = Math.max(aBytes.length, bBytes.length);

  for (let i = 0; i < length; i++) {
    difference |=
      (aBytes[i] ?? 0) ^ (bBytes[i] ?? 0);
  }

  return difference === 0;
}

function base64UrlEncode(bytes: Uint8Array): string {
  let binary = "";

  for (const byte of bytes) {
    binary += String.fromCharCode(byte);
  }

  return btoa(binary)
    .replace(/=/g, "")
    .replace(/\+/g, "-")
    .replace(/\//g, "_");
}

function encodeJson(value: unknown): string {
  return base64UrlEncode(
    new TextEncoder().encode(JSON.stringify(value)),
  );
}

function decodePrivateKey(pem: string): Uint8Array {
  const cleaned = pem
    .replace("-----BEGIN PRIVATE KEY-----", "")
    .replace("-----END PRIVATE KEY-----", "")
    .replace(/\s/g, "");

  const binary = atob(cleaned);

  return Uint8Array.from(
    binary,
    (character) => character.charCodeAt(0),
  );
}

async function getFirebaseAccessToken(
  serviceAccount: Record<string, string>,
): Promise<string> {
  const issuedAt = Math.floor(Date.now() / 1000);

  const header = {
    alg: "RS256",
    typ: "JWT",
  };

  const claims = {
    iss: serviceAccount.client_email,
    scope: FCM_SCOPE,
    aud: GOOGLE_TOKEN_URL,
    iat: issuedAt,
    exp: issuedAt + 3600,
  };

  const unsignedToken =
    `${encodeJson(header)}.${encodeJson(claims)}`;

  const privateKey = await crypto.subtle.importKey(
    "pkcs8",
    decodePrivateKey(serviceAccount.private_key),
    {
      name: "RSASSA-PKCS1-v1_5",
      hash: "SHA-256",
    },
    false,
    ["sign"],
  );

  const signature = new Uint8Array(
    await crypto.subtle.sign(
      "RSASSA-PKCS1-v1_5",
      privateKey,
      new TextEncoder().encode(unsignedToken),
    ),
  );

  const assertion =
    `${unsignedToken}.${base64UrlEncode(signature)}`;

  const response = await fetch(GOOGLE_TOKEN_URL, {
    method: "POST",
    headers: {
      "Content-Type": "application/x-www-form-urlencoded",
    },
    body: new URLSearchParams({
      grant_type:
        "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });

  const result = await response.json();

  if (!response.ok) {
    console.error(
      "PHUTHI Google authentication failed:",
      response.status,
    );
    throw new Error("Google authentication failed.");
  }

  if (typeof result.access_token !== "string") {
    throw new Error("Google did not return an access token.");
  }

  return result.access_token;
}

async function sendFirebaseNotification(
  accessToken: string,
  fid: string,
  title: string,
  body: string,
): Promise<string | null> {
  const response = await fetch(
    `https://fcm.googleapis.com/v1/projects/${FIREBASE_PROJECT_ID}/messages:send`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        message: {
          fid,
          notification: {
            title,
            body,
          },
          android: {
            priority: "HIGH",
          },
          webpush: {
            notification: {
              title,
              body,
              icon: "/icons/Icon-192.png",
            },
            fcm_options: {
              link: "/",
            },
          },
        },
      }),
    },
  );

  const result = await response.json();

  if (!response.ok) {
    console.error(
      "Firebase delivery failed:",
      response.status,
      result.error?.message ?? "Unknown error",
    );

    throw new Error("Firebase rejected this notification.");
  }

  return typeof result.name === "string"
    ? result.name
    : null;
}

export default {
  fetch: withSupabase(
    { auth: "none" },
    async (req, ctx) => {
      if (req.method !== "POST") {
        return Response.json(
          { error: "Method not allowed." },
          { status: 405 },
        );
      }

      try {
        // 1. Authenticate the database request.
        const expectedSecret =
          Deno.env.get("PHUTHI_PUSH_SECRET");

        const suppliedSecret =
          req.headers.get("x-phuthi-push-secret");

        if (
          !expectedSecret ||
          !suppliedSecret ||
          !constantTimeEquals(
            suppliedSecret,
            expectedSecret,
          )
        ) {
          return Response.json(
            { error: "Unauthorized." },
            { status: 401 },
          );
        }

        // 2. Read and validate the request.
        const requestData = await req.json();

        const {
          user_id,
          title,
          body,
        } = requestData;

        const uuidPattern =
          /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

        if (
          typeof user_id !== "string" ||
          !uuidPattern.test(user_id) ||
          typeof title !== "string" ||
          !title.trim() ||
          typeof body !== "string" ||
          !body.trim()
        ) {
          return Response.json(
            {
              error:
                "A valid user_id, title and body are required.",
            },
            { status: 400 },
          );
        }

        if (
          title.length > 120 ||
          body.length > 1000
        ) {
          return Response.json(
            { error: "Notification text is too long." },
            { status: 400 },
          );
        }

        // 3. Retrieve only this recipient's active devices.
        const { data: devices, error: deviceError } =
          await ctx.supabaseAdmin
            .from("push_devices")
            .select("firebase_installation_id")
            .eq("user_id", user_id)
            .eq("is_active", true);

        if (deviceError) {
          console.error("PHUTHI DEVICE QUERY ERROR:", {
            message: deviceError.message,
            code: deviceError.code,
            details: deviceError.details,
            hint: deviceError.hint,
          });

          throw new Error("Could not retrieve registered devices.");
        }

        if (!devices || devices.length === 0) {
          return Response.json({
            success: true,
            message: "No active devices registered.",
            devices_found: 0,
            sent: 0,
            failed: 0,
          });
        }

        // 4. Load Firebase credentials securely.
        const encodedCredentials =
          Deno.env.get("FCM_SERVICE_ACCOUNT_JSON_B64");

        if (!encodedCredentials) {
          throw new Error(
            "Firebase credentials are not configured.",
          );
        }

        const credentialsJson =
          new TextDecoder().decode(
            Uint8Array.from(
              atob(encodedCredentials),
              (character) => character.charCodeAt(0),
            ),
          );

        const serviceAccount =
          JSON.parse(credentialsJson);

        if (
          serviceAccount.project_id !==
          FIREBASE_PROJECT_ID
        ) {
          throw new Error(
            "Firebase project ID does not match.",
          );
        }

        // 5. Obtain one access token for all devices.
        const accessToken =
          await getFirebaseAccessToken(serviceAccount);

        // 6. Send to every active registered device.
        let sent = 0;
        let failed = 0;

        for (const device of devices) {
          const fid = device.firebase_installation_id;

          if (!fid) {
            failed++;
            continue;
          }

          try {
            await sendFirebaseNotification(
              accessToken,
              fid,
              title.trim(),
              body.trim(),
            );

            sent++;
          } catch (error) {
            failed++;

            console.error(
              "PHUTHI device notification failed:",
              error,
            );
          }
        }

        return Response.json({
          success: failed === 0,
          message: "Push notification processing completed.",
          devices_found: devices.length,
          sent,
          failed,
        });
      } catch (error) {
        console.error("PHUTHI push error:", error);

        return Response.json(
          {
            success: false,
            error: error instanceof Error
              ? error.message
              : "Notification sending failed.",
          },
          { status: 500 },
        );
      }
    },
  ),
};
