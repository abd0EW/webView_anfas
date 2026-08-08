import {onRequest} from "firebase-functions/v2/https";
import {initializeApp} from "firebase-admin/app";
import {getMessaging} from "firebase-admin/messaging";

initializeApp();

export const registerDevice = onRequest(
  {
    region: "us-central1",
    cors: true,
  },
  async (request, response) => {
    if (request.method !== "POST") {
      response.status(405).json({
        message: "Method not allowed",
      });
      return;
    }

    const token = request.body?.fcm_token;

    if (typeof token !== "string" || token.trim().length === 0) {
      response.status(400).json({
        message: "FCM token is required",
      });
      return;
    }

    try {
      const messageId = await getMessaging().send({
        token: token.trim(),
        notification: {
          title: "مرحبًا بك",
          body: "أهلًا بك في تطبيق أنفاس العود",
        },
        data: {
          type: "welcome",
          url: "https://salla.sa/anfas_aloud",
        },
        android: {
          priority: "high",
          notification: {
            channelId: "high_importance_channel",
          },
        },
      });

      response.status(200).json({
        success: true,
        messageId: messageId,
      });
    } catch (error) {
      console.error("Notification error:", error);

      response.status(500).json({
        success: false,
        message: "Failed to send notification",
      });
    }
  },
);