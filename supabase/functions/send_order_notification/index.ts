// import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
// import { createClient } from "jsr:@supabase/supabase-js@2";

// import { initializeApp, cert } from "npm:firebase-admin/app";
// import { getMessaging } from "npm:firebase-admin/messaging";
// console.log(Deno.env.get("FIREBASE_PRIVATE_KEY"));
// const app = initializeApp({
//   credential: cert({
//     projectId: Deno.env.get("FIREBASE_PROJECT_ID"),
//     clientEmail: Deno.env.get("FIREBASE_CLIENT_EMAIL"),
//     privateKey: Deno.env.get("FIREBASE_PRIVATE_KEY")?.replace(/\\n/g, "\n"),
//   }),
// });

// const messaging = getMessaging(app);

// serve(async () => {
//   try {
//     const supabase = createClient(
//       Deno.env.get("SUPABASE_URL")!,
//       Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
//     );

//     const { data, error } = await supabase
//       .from("device_tokens")
//       .select("token");

//     if (error) throw error;

//     if (!data || data.length === 0) {
//       return new Response(
//         JSON.stringify({
//           success: false,
//           message: "No device tokens found",
//         }),
//         {
//           headers: {
//             "Content-Type": "application/json",
//           },
//         }
//       );
//     }

//     const results = [];

//     for (const device of data) {
//       try {
//         const id = await messaging.send({
//           token: device.token,
//           notification: {
//             title: "🚀 اختبار",
//             body: "أول إشعار من Supabase",
//           },
//           android: {
//             priority: "high",
//           },
//         });

//         results.push({
//           token: device.token,
//           messageId: id,
//           success: true,
//         });
//       } catch (e) {
//         results.push({
//           token: device.token,
//           success: false,
//           error: String(e),
//         });
//       }
//     }

//     return new Response(
//       JSON.stringify({
//         success: true,
//         results,
//       }),
//       {
//         headers: {
//           "Content-Type": "application/json",
//         },
//       }
//     );
//   } catch (e) {
//     return new Response(
//       JSON.stringify({
//         success: false,
//         error: String(e),
//       }),
//       {
//         status: 500,
//         headers: {
//           "Content-Type": "application/json",
//         },
//       }
//     );
//   }
// });
import {
  createClient,
  SupabaseClient,
} from "npm:@supabase/supabase-js@2";

import { GoogleAuth } from "npm:google-auth-library@9";

const responseHeaders = {
  "Content-Type": "application/json",
  "Access-Control-Allow-Origin": "*",
};

const MAX_TOKEN_ATTEMPTS = 10;
const TOKEN_RETRY_DELAY_MS = 3000;

const NEW_TOKEN_MAX_ATTEMPTS = 5;
const NEW_TOKEN_RETRY_DELAY_MS = 3000;

Deno.serve(async (request: Request) => {
  try {
    debugLog("REQUEST RECEIVED", {
      method: request.method,
      url: request.url,
      contentType: request.headers.get("content-type"),
      userAgent: request.headers.get("user-agent"),
      timestamp: new Date().toISOString(),
    });

    if (request.method === "OPTIONS") {
      debugLog("CORS OPTIONS REQUEST");

      return new Response("ok", {
        headers: {
          ...responseHeaders,
          "Access-Control-Allow-Headers":
            "authorization, x-client-info, apikey, content-type",
          "Access-Control-Allow-Methods": "POST, OPTIONS",
        },
      });
    }

    if (request.method !== "POST") {
      debugLog("INVALID METHOD", {
        receivedMethod: request.method,
        allowedMethod: "POST",
      });

      return jsonResponse(
        {
          success: false,
          message: "Method not allowed",
        },
        405,
      );
    }

    let body: Record<string, any>;

    try {
      body = await request.json();

      debugLog("SALLA WEBHOOK BODY", body);
    } catch (error) {
      debugLog("BODY PARSE ERROR", {
        error:
          error instanceof Error ? error.message : String(error),
      });

      return jsonResponse(
        {
          success: false,
          message: "البيانات المرسلة ليست JSON صالحًا",
        },
        400,
      );
    }

    const event = String(body.event ?? "");

    debugLog("EVENT CHECK", {
      receivedEvent: event,
      expectedEvent: "customer.login",
      isCustomerLogin: event === "customer.login",
    });

    if (event !== "customer.login") {
      debugLog("EVENT IGNORED", {
        event: event || "unknown",
      });

      return jsonResponse({
        success: true,
        notificationSent: false,
        message: `تم تجاهل الحدث: ${event || "unknown"}`,
      });
    }

    const customerData =
      body.data && typeof body.data === "object" ? body.data : {};

    const customerId = customerData.id;

    debugLog("CUSTOMER DATA", {
      customerId,
      firstName: customerData.first_name ?? null,
      lastName: customerData.last_name ?? null,
      fullName: customerData.full_name ?? null,
      email: customerData.email ?? null,
      mobile: customerData.mobile ?? null,
      mobileCode: customerData.mobile_code ?? null,
    });

    if (
      customerId === null ||
      customerId === undefined ||
      String(customerId).trim().length === 0
    ) {
      throw new Error("Customer ID غير موجود داخل بيانات سلة");
    }

    const firstName = getCustomerFirstName(customerData);

    const title = "تم تسجيل الدخول بنجاح";

    const notificationBody = `أهلًا ${firstName}، سعداء بعودتك إلى متجر أنفاس العود`;

    debugLog("NOTIFICATION CONTENT", {
      title,
      body: notificationBody,
      customerId,
      event,
    });

    const supabaseUrl = Deno.env.get("SUPABASE_URL");

    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

    debugLog("SUPABASE ENV CHECK", {
      supabaseUrlExists: Boolean(supabaseUrl),
      supabaseUrl: supabaseUrl ? maskUrl(supabaseUrl) : null,
      serviceRoleKeyExists: Boolean(serviceRoleKey),
      serviceRoleKeyLength: serviceRoleKey?.length ?? 0,
    });

    if (!supabaseUrl || !serviceRoleKey) {
      throw new Error("بيانات Supabase الداخلية ناقصة");
    }

    const supabase = createClient(supabaseUrl, serviceRoleKey);

    debugLog("SUPABASE CLIENT CREATED", {
      success: true,
    });

    // ستحصل هذه الدالة الآن على أحدث توكن وتنظف التوكنات القديمة تلقائياً
    const tokens = await getCustomerTokensWithRetry({
      supabase,
      customerId,
      maxAttempts: MAX_TOKEN_ATTEMPTS,
      retryDelayMs: TOKEN_RETRY_DELAY_MS,
    });

    debugLog("CUSTOMER TOKENS FINAL RESULT", {
      customerId,
      tokenCount: tokens.length,
      tokens: tokens.map(maskToken),
    });

    if (tokens.length === 0) {
      debugLog("NO CUSTOMER TOKENS", {
        customerId,
      });

      return jsonResponse({
        success: true,
        notificationSent: false,
        message: `لا يوجد توكن مرتبط بالعميل رقم ${customerId}`,
        event,
        customerId,
        totalTokens: 0,
        sent: 0,
        failed: 0,
      });
    }

    const projectId = Deno.env.get("FIREBASE_PROJECT_ID");

    const clientEmail = Deno.env.get("FIREBASE_CLIENT_EMAIL");

    const privateKey = Deno.env
      .get("FIREBASE_PRIVATE_KEY")
      ?.replace(/\\n/g, "\n");

    debugLog("FIREBASE ENV CHECK", {
      projectIdExists: Boolean(projectId),
      projectId: projectId ?? null,
      clientEmailExists: Boolean(clientEmail),
      clientEmail: clientEmail ? maskEmail(clientEmail) : null,
      privateKeyExists: Boolean(privateKey),
      privateKeyLength: privateKey?.length ?? 0,
      privateKeyHasHeader:
        privateKey?.includes("-----BEGIN PRIVATE KEY-----") ?? false,
      privateKeyHasFooter:
        privateKey?.includes("-----END PRIVATE KEY-----") ?? false,
    });

    if (!projectId || !clientEmail || !privateKey) {
      throw new Error("بيانات Firebase ناقصة في Supabase Secrets");
    }

    const auth = new GoogleAuth({
      credentials: {
        project_id: projectId,
        client_email: clientEmail,
        private_key: privateKey,
      },
      scopes: [
        "https://www.googleapis.com/auth/firebase.messaging",
      ],
    });

    const authClient = await auth.getClient();

    const accessTokenResult = await authClient.getAccessToken();

    const accessToken =
      typeof accessTokenResult === "string"
        ? accessTokenResult
        : accessTokenResult.token;

    debugLog("FIREBASE ACCESS TOKEN RESULT", {
      accessTokenCreated: Boolean(accessToken),
      accessTokenLength: accessToken?.length ?? 0,
    });

    if (!accessToken) {
      throw new Error("فشل إنشاء Firebase Access Token");
    }

    debugLog("START SENDING NOTIFICATIONS", {
      customerId,
      totalTokens: tokens.length,
    });

    const results = await Promise.allSettled(
      tokens.map((token, index) => {
        debugLog(
          `START TOKEN ${index + 1} OF ${tokens.length}`,
          {
            customerId,
            token: maskToken(token),
          },
        );

        return sendFirebaseNotification({
          token,
          title,
          body: notificationBody,
          event,
          customerId,
          projectId,
          accessToken,
          supabase,
          allowTokenRetry: true,
        });
      }),
    );

    const sent = results.filter(
      (result) =>
        result.status === "fulfilled" && result.value.sent === true,
    ).length;

    const invalidTokensRemoved = results.filter(
      (result) =>
        result.status === "fulfilled" &&
        result.value.invalidToken === true,
    ).length;

    const failed = results.filter(
      (result) => result.status === "rejected",
    ).length;

    const errors = results
      .map((result, index) => {
        if (result.status === "fulfilled") {
          return null;
        }

        return {
          token: maskToken(tokens[index]),
          error:
            result.reason instanceof Error
              ? result.reason.message
              : String(result.reason),
        };
      })
      .filter(
        (item): item is { token: string; error: string } => item !== null,
      );

    debugLog("FINAL RESULT", {
      success: sent > 0,
      event,
      customerId,
      totalTokens: tokens.length,
      sent,
      failed,
      invalidTokensRemoved,
      errors,
    });

    return jsonResponse({
      success: sent > 0,
      notificationSent: sent > 0,
      message:
        sent > 0
          ? "تم إرسال إشعار تسجيل الدخول للعميل"
          : invalidTokensRemoved > 0
          ? "تم حذف التوكن غير الصالح، ولم يظهر توكن جديد خلال مدة الانتظار"
          : "فشل إرسال الإشعار",
      event,
      customerId,
      totalTokens: tokens.length,
      sent,
      failed,
      invalidTokensRemoved,
      errors,
    });
  } catch (error) {
    debugLog("FUNCTION ERROR", {
      error: error instanceof Error ? error.message : String(error),
      stack: error instanceof Error ? error.stack : null,
    });

    return jsonResponse(
      {
        success: false,
        notificationSent: false,
        error: error instanceof Error ? error.message : String(error),
      },
      500,
    );
  }
});

type GetCustomerTokensParams = {
  supabase: SupabaseClient;
  customerId: number | string;
  maxAttempts: number;
  retryDelayMs: number;
};

async function getCustomerTokensWithRetry({
  supabase,
  customerId,
  maxAttempts,
  retryDelayMs,
}: GetCustomerTokensParams): Promise<string[]> {
  for (let attempt = 1; attempt <= maxAttempts; attempt++) {
    debugLog(`SUPABASE TOKEN ATTEMPT ${attempt}`, {
      customerId,
      attempt,
      maxAttempts,
    });

    // 1. استعلام التوكنات مرتبة من الأحدث إلى الأقدم عبر created_at
    const { data: devices, error } = await supabase
      .from("device_tokens")
      .select("token, created_at")
      .eq("customer_id", customerId)
      .order("created_at", { ascending: false });

    if (error) {
      throw new Error(`خطأ في قراءة توكنات العميل: ${error.message}`);
    }

    const rawTokens = (devices ?? [])
      .map((device: { token: string | null }) => device.token)
      .filter(
        (token): token is string =>
          typeof token === "string" && token.trim().length > 0,
      )
      .map((token) => token.trim());

    // إزالة أي تكرارات مع الحفاظ على ترتيب الأحدث أولاً
    const uniqueTokens = [...new Set<string>(rawTokens)];

    debugLog(`SUPABASE QUERY RESULT ${attempt}`, {
      customerId,
      rowsCount: devices?.length ?? 0,
      tokenCount: uniqueTokens.length,
      tokens: uniqueTokens.map(maskToken),
    });

    if (uniqueTokens.length > 0) {
      const latestToken = uniqueTokens[0];
      const oldTokens = uniqueTokens.slice(1);

      // 2. حذف أي توكن قديم ينتمي لنفس العميل لحفظ الجدول نظيفاً ومنع الإشعارات المكررة
      if (oldTokens.length > 0) {
        debugLog("CLEANING OLD TOKENS", {
          customerId,
          latestToken: maskToken(latestToken),
          oldTokensCount: oldTokens.length,
        });

        const { error: deleteError } = await supabase
          .from("device_tokens")
          .delete()
          .eq("customer_id", customerId)
          .neq("token", latestToken);

        if (deleteError) {
          debugLog("FAILED TO DELETE OLD TOKENS", deleteError.message);
        } else {
          debugLog("OLD TOKENS DELETED SUCCESSFULLY");
        }
      }

      // 3. إرجاع أحدث توكن فقط لإرسال الإشعار إليه
      return [latestToken];
    }

    if (attempt < maxAttempts) {
      await delay(retryDelayMs);
    }
  }

  return [];
}

type SendNotificationParams = {
  token: string;
  title: string;
  body: string;
  event: string;
  customerId: number | string;
  projectId: string;
  accessToken: string;
  supabase: SupabaseClient;
  allowTokenRetry?: boolean;
};

type SendNotificationResult = {
  sent: boolean;
  invalidToken: boolean;
  tokenDeleted: boolean;
  retried: boolean;
};

async function sendFirebaseNotification({
  token,
  title,
  body,
  event,
  customerId,
  projectId,
  accessToken,
  supabase,
  allowTokenRetry = true,
}: SendNotificationParams): Promise<SendNotificationResult> {
  const firebaseUrl = `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`;

  const firebasePayload = {
    message: {
      token,
      notification: {
        title,
        body,
      },
      data: {
        type: event,
        salla_event: event,
        customer_id: String(customerId),
      },
      android: {
        priority: "high",
        notification: {
          channel_id: "high_importance_channel",
          sound: "default",
        },
      },
    },
  };

  debugLog("FIREBASE REQUEST", {
    customerId,
    token: maskToken(token),
    allowTokenRetry,
  });

  let firebaseResponse: Response;

  try {
    firebaseResponse = await fetch(firebaseUrl, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(firebasePayload),
    });
  } catch (error) {
    debugLog("FIREBASE FETCH ERROR", {
      customerId,
      token: maskToken(token),
      error: error instanceof Error ? error.message : String(error),
    });

    throw error;
  }

  const firebaseResultText = await firebaseResponse.text();

  let firebaseResult: Record<string, any> = {};

  try {
    firebaseResult = JSON.parse(firebaseResultText);
  } catch {
    firebaseResult = {
      raw: firebaseResultText,
    };
  }

  debugLog("FIREBASE RESPONSE", {
    customerId,
    token: maskToken(token),
    status: firebaseResponse.status,
    ok: firebaseResponse.ok,
    result: firebaseResult,
  });

  if (firebaseResponse.ok) {
    debugLog("NOTIFICATION SENT SUCCESSFULLY", {
      customerId,
      token: maskToken(token),
    });

    return {
      sent: true,
      invalidToken: false,
      tokenDeleted: false,
      retried: !allowTokenRetry,
    };
  }

  const details = firebaseResult?.error?.details;

  let errorCode: string | null = null;

  if (Array.isArray(details)) {
    const fcmErrorDetail = details.find(
      (detail: Record<string, unknown>) =>
        detail?.["@type"] ===
        "type.googleapis.com/google.firebase.fcm.v1.FcmError",
    );

    if (typeof fcmErrorDetail?.errorCode === "string") {
      errorCode = fcmErrorDetail.errorCode;
    }
  }

  const errorMessage =
    typeof firebaseResult?.error?.message === "string"
      ? firebaseResult.error.message
      : null;

  const errorStatus =
    typeof firebaseResult?.error?.status === "string"
      ? firebaseResult.error.status
      : null;

  const isInvalidToken =
    errorCode === "UNREGISTERED" ||
    errorMessage === "NotRegistered" ||
    errorMessage === "Requested entity was not found." ||
    (firebaseResponse.status === 404 && errorStatus === "NOT_FOUND");

  debugLog("FIREBASE ERROR ANALYSIS", {
    customerId,
    token: maskToken(token),
    errorCode,
    errorMessage,
    errorStatus,
    isInvalidToken,
    allowTokenRetry,
  });

  if (isInvalidToken) {
    const deletionResult = await deleteInvalidToken({
      supabase,
      token,
    });

    debugLog("INVALID TOKEN CLEANUP RESULT", {
      customerId,
      token: maskToken(token),
      deleted: deletionResult.deleted,
      deletedRows: deletionResult.deletedRows,
      error: deletionResult.error,
    });

    if (allowTokenRetry) {
      const newToken = await waitForNewCustomerToken({
        supabase,
        customerId,
        invalidToken: token,
        maxAttempts: NEW_TOKEN_MAX_ATTEMPTS,
        retryDelayMs: NEW_TOKEN_RETRY_DELAY_MS,
      });

      if (newToken) {
        debugLog("RETRYING NOTIFICATION WITH NEW TOKEN", {
          customerId,
          oldToken: maskToken(token),
          newToken: maskToken(newToken),
        });

        return sendFirebaseNotification({
          token: newToken,
          title,
          body,
          event,
          customerId,
          projectId,
          accessToken,
          supabase,
          allowTokenRetry: false,
        });
      }

      debugLog("NEW TOKEN NOT FOUND AFTER WAITING", {
        customerId,
        attempts: NEW_TOKEN_MAX_ATTEMPTS,
        totalWaitMs:
          NEW_TOKEN_MAX_ATTEMPTS * NEW_TOKEN_RETRY_DELAY_MS,
      });
    }

    return {
      sent: false,
      invalidToken: true,
      tokenDeleted: deletionResult.deleted,
      retried: !allowTokenRetry,
    };
  }

  throw new Error(
    `Firebase Error ${firebaseResponse.status}: ${JSON.stringify(
      firebaseResult,
    )}`,
  );
}

type WaitForNewTokenParams = {
  supabase: SupabaseClient;
  customerId: number | string;
  invalidToken: string;
  maxAttempts: number;
  retryDelayMs: number;
};

async function waitForNewCustomerToken({
  supabase,
  customerId,
  invalidToken,
  maxAttempts,
  retryDelayMs,
}: WaitForNewTokenParams): Promise<string | null> {
  debugLog("WAITING FOR NEW TOKEN START", {
    customerId,
    invalidToken: maskToken(invalidToken),
    maxAttempts,
    retryDelayMs,
  });

  for (let attempt = 1; attempt <= maxAttempts; attempt++) {
    debugLog(`WAIT FOR NEW TOKEN ATTEMPT ${attempt}`, {
      customerId,
      attempt,
      maxAttempts,
    });

    await delay(retryDelayMs);

    const { data: devices, error } = await supabase
      .from("device_tokens")
      .select("token")
      .eq("customer_id", customerId)
      .neq("token", invalidToken);

    if (error) {
      throw new Error(`فشل البحث عن التوكن الجديد: ${error.message}`);
    }

    const newTokens = (devices ?? [])
      .map((device: { token: string | null }) => device.token)
      .filter(
        (token): token is string =>
          typeof token === "string" && token.trim().length > 0,
      )
      .map((token) => token.trim());

    debugLog(`NEW TOKEN QUERY RESULT ${attempt}`, {
      customerId,
      tokensFound: newTokens.length,
      tokens: newTokens.map(maskToken),
    });

    if (newTokens.length > 0) {
      const newToken = newTokens[0];

      debugLog("NEW CUSTOMER TOKEN FOUND", {
        customerId,
        attempt,
        newToken: maskToken(newToken),
      });

      return newToken;
    }
  }

  return null;
}

type DeleteInvalidTokenParams = {
  supabase: SupabaseClient;
  token: string;
};

type DeleteInvalidTokenResult = {
  deleted: boolean;
  deletedRows: number;
  error: string | null;
};

async function deleteInvalidToken({
  supabase,
  token,
}: DeleteInvalidTokenParams): Promise<DeleteInvalidTokenResult> {
  debugLog("DELETE INVALID TOKEN START", {
    token: maskToken(token),
  });

  const { data, error, count } = await supabase
    .from("device_tokens")
    .delete({ count: "exact" })
    .eq("token", token)
    .select("id");

  if (error) {
    debugLog("DELETE INVALID TOKEN FAILED", {
      token: maskToken(token),
      error: error.message,
    });

    return {
      deleted: false,
      deletedRows: 0,
      error: error.message,
    };
  }

  const deletedRows = count ?? data?.length ?? 0;

  debugLog("DELETE INVALID TOKEN SUCCESS", {
    token: maskToken(token),
    deletedRows,
    deletedIds: (data ?? []).map((row: { id: unknown }) => row.id),
  });

  return {
    deleted: deletedRows > 0,
    deletedRows,
    error: null,
  };
}

function getCustomerFirstName(data: Record<string, unknown>) {
  if (
    typeof data.first_name === "string" &&
    data.first_name.trim().length > 0
  ) {
    return data.first_name.trim();
  }

  if (
    typeof data.full_name === "string" &&
    data.full_name.trim().length > 0
  ) {
    return data.full_name.trim().split(/\s+/)[0];
  }

  return "عميلنا";
}

function maskToken(token: string) {
  if (!token) {
    return "EMPTY_TOKEN";
  }

  if (token.length <= 12) {
    return "***";
  }

  return `${token.slice(0, 6)}...${token.slice(-6)}`;
}

function maskEmail(email: string) {
  const parts = email.split("@");

  if (parts.length !== 2) {
    return "***";
  }

  const name = parts[0];
  const domain = parts[1];

  const visibleName =
    name.length > 3 ? name.slice(0, 3) : name.slice(0, 1);

  return `${visibleName}***@${domain}`;
}

function maskUrl(url: string) {
  try {
    const parsedUrl = new URL(url);

    return `${parsedUrl.protocol}//${parsedUrl.hostname}`;
  } catch {
    return "***";
  }
}

function delay(milliseconds: number) {
  return new Promise<void>((resolve) => {
    setTimeout(resolve, milliseconds);
  });
}

function debugLog(step: string, data?: unknown) {
  console.log(`\n========== ${step} ==========`);

  if (data !== undefined) {
    if (typeof data === "string") {
      console.log(data);
    } else {
      try {
        console.log(JSON.stringify(data, null, 2));
      } catch {
        console.log(data);
      }
    }
  }

  console.log(`========== END ${step} ==========\n`);
}

function jsonResponse(data: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(data, null, 2), {
    status,
    headers: responseHeaders,
  });
}