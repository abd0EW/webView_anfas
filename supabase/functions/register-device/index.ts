
import { createClient } from "@supabase/supabase-js";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

const deno = (globalThis as any).Deno;

if (!deno || typeof deno.serve !== "function") {
  throw new Error("Deno runtime is not available");
}

deno.serve(async (request: Request) => {
  try {
    console.log(
      "========== REGISTER DEVICE START ==========",
    );

    console.log("Method:", request.method);

    if (request.method === "OPTIONS") {
      console.log("CORS request received");

      return new Response("ok", {
        headers: corsHeaders,
      });
    }

    if (request.method !== "POST") {
      console.log(
        "Invalid method:",
        request.method,
      );

      return jsonResponse(
        {
          success: false,
          message: "Method not allowed",
        },
        405,
      );
    }

    const body = await request.json();

    console.log(
      "Request body:",
      JSON.stringify(
        {
          customer_id: body.customer_id,
          token:
            typeof body.token === "string"
              ? maskToken(body.token)
              : body.token,
        },
        null,
        2,
      ),
    );

    const customerId = body.customer_id;
    const token = body.token;

    console.log(
      "Customer ID:",
      customerId,
    );

    console.log(
      "FCM Token:",
      typeof token === "string"
        ? maskToken(token)
        : token,
    );

    if (
      customerId === null ||
      customerId === undefined ||
      String(customerId).trim().length === 0
    ) {
      console.log(
        "customer_id is missing",
      );

      return jsonResponse(
        {
          success: false,
          message:
            "customer_id is required",
        },
        400,
      );
    }

    if (
      typeof token !== "string" ||
      token.trim().length === 0
    ) {
      console.log(
        "token is missing",
      );

      return jsonResponse(
        {
          success: false,
          message: "token is required",
        },
        400,
      );
    }

    const supabaseUrl =
      deno.env.get(
        "SUPABASE_URL",
      );

    const serviceRoleKey =
      deno.env.get(
        "SUPABASE_SERVICE_ROLE_KEY",
      );

    console.log(
      "Supabase URL exists:",
      Boolean(supabaseUrl),
    );

    console.log(
      "Service role key exists:",
      Boolean(serviceRoleKey),
    );

    if (
      !supabaseUrl ||
      !serviceRoleKey
    ) {
      throw new Error(
        "Supabase environment variables are missing",
      );
    }

    const supabase =
      createClient(
        supabaseUrl,
        serviceRoleKey,
      );

    console.log(
      "Supabase client created",
    );

    const cleanCustomerId =
      String(customerId).trim();

    const cleanToken =
      token.trim();

    /*
     * نحذف أي توكنات قديمة مرتبطة
     * بنفس العميل، مع الاحتفاظ بالتوكن الحالي.
     */
    const {
      error: deleteOldTokensError,
      count: deletedOldTokensCount,
    } = await supabase
      .from("device_tokens")
      .delete({
        count: "exact",
      })
      .eq(
        "customer_id",
        cleanCustomerId,
      )
      .neq(
        "token",
        cleanToken,
      );

    if (deleteOldTokensError) {
      throw new Error(
        `Old tokens delete failed: ${deleteOldTokensError.message}`,
      );
    }

    console.log(
      "Old tokens deleted:",
      {
        customerId:
          cleanCustomerId,
        deletedCount:
          deletedOldTokensCount ?? 0,
      },
    );

    /*
     * نبحث عن التوكن الحالي.
     *
     * لو موجود، نحدث customer_id.
     * لو غير موجود، ننشئ صفًا جديدًا.
     */
    const {
      data: existingDevice,
      error: searchError,
    } = await supabase
      .from("device_tokens")
      .select(
        "id, customer_id, token",
      )
      .eq(
        "token",
        cleanToken,
      )
      .maybeSingle();

    if (searchError) {
      throw new Error(
        `Device search failed: ${searchError.message}`,
      );
    }

    console.log(
      "Existing device:",
      existingDevice
        ? {
            id:
              existingDevice.id,
            customer_id:
              existingDevice.customer_id,
            token:
              maskToken(
                existingDevice.token,
              ),
          }
        : null,
    );

    let savedDevice;

    if (existingDevice) {
      console.log(
        "Updating existing device token",
      );

      const {
        data,
        error,
      } = await supabase
        .from("device_tokens")
        .update({
          customer_id:
            cleanCustomerId,
        })
        .eq(
          "token",
          cleanToken,
        )
        .select(
          "id, customer_id, token",
        )
        .single();

      if (error) {
        throw new Error(
          `Device update failed: ${error.message}`,
        );
      }

      savedDevice = data;
    } else {
      console.log(
        "Creating new device token",
      );

      const {
        data,
        error,
      } = await supabase
        .from("device_tokens")
        .insert({
          customer_id:
            cleanCustomerId,
          token:
            cleanToken,
        })
        .select(
          "id, customer_id, token",
        )
        .single();

      if (error) {
        throw new Error(
          `Device insert failed: ${error.message}`,
        );
      }

      savedDevice = data;
    }

    console.log(
      "Device saved successfully:",
      {
        id:
          savedDevice.id,
        customer_id:
          savedDevice.customer_id,
        token:
          maskToken(
            savedDevice.token,
          ),
      },
    );

    console.log(
      "========== REGISTER DEVICE END ==========",
    );

    return jsonResponse({
      success: true,
      message:
        "تم ربط العميل بالجهاز بنجاح",
      deletedOldTokens:
        deletedOldTokensCount ?? 0,
      device: {
        id:
          savedDevice.id,
        customer_id:
          savedDevice.customer_id,
        token:
          maskToken(
            savedDevice.token,
          ),
      },
    });
  } catch (error) {
    console.error(
      "Register device error:",
      error,
    );

    return jsonResponse(
      {
        success: false,
        error:
          error instanceof Error
            ? error.message
            : String(error),
      },
      500,
    );
  }
});

function maskToken(
  token: string,
) {
  if (token.length <= 12) {
    return "***";
  }

  return `${token.slice(0, 6)}...${token.slice(-6)}`;
}

function jsonResponse(
  data: Record<string, unknown>,
  status = 200,
) {
  return new Response(
    JSON.stringify(
      data,
      null,
      2,
    ),
    {
      status,
      headers:
        corsHeaders,
    },
  );
}