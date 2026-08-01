import cors from "@fastify/cors";
import rateLimit from "@fastify/rate-limit";
import swagger from "@fastify/swagger";
import swaggerUi from "@fastify/swagger-ui";
import Fastify from "fastify";
import { ZodError } from "zod";
import { config, corsOrigins } from "./config.js";
import { pool } from "./database/pool.js";
import { ApiError } from "./lib/errors.js";
import { authRoutes } from "./modules/auth/routes.js";
import { bookingRoutes } from "./modules/bookings/routes.js";
import { businessManagementRoutes } from "./modules/business-management/routes.js";
import { businessPostsRoutes } from "./modules/business-posts/routes.js";
import { businessInventoryRoutes } from "./modules/business-inventory/routes.js";
import { businessAmapImportRoutes } from "./modules/business-amap-import/routes.js";
import { couponRoutes } from "./modules/coupons/routes.js";
import { messagingRoutes } from "./modules/messaging/routes.js";
import { notificationRoutes } from "./modules/notifications/routes.js";
import { placeRoutes } from "./modules/places/routes.js";
import { platformAdminRoutes } from "./modules/platform-admin/routes.js";
import { reviewRoutes } from "./modules/reviews/routes.js";
import { scanSessionRoutes } from "./modules/scan-sessions/routes.js";
import { catalogRoutes } from "./modules/catalogs/routes.js";
import { directoryRoutes } from "./modules/directory/routes.js";
import { discoveryEventsRoutes } from "./modules/discovery-events/routes.js";
import { businessSocialRoutes } from "./modules/business-social/routes.js";
import { mapRoutes } from "./modules/map/routes.js";
import { uploadRoutes } from "./modules/uploads/routes.js";
import { userRoutes } from "./modules/users/routes.js";
import { walletRoutes } from "./modules/wallet/routes.js";
import { publicShareRoutes } from "./modules/public-share/routes.js";
import { authPlugin } from "./plugins/auth.js";

export async function buildApp() {
  const app = Fastify({
    logger: { level: config.LOG_LEVEL },
    requestIdHeader: "x-request-id",
    genReqId: (request) => String(request.headers["x-request-id"] ?? crypto.randomUUID()),
    bodyLimit: 1_000_000,
    trustProxy: true
  });
  await app.register(cors, {
    origin: (origin, callback) => {
      if (!origin || corsOrigins.has(origin)) callback(null, true);
      else callback(new Error("Origin is not allowed"), false);
    },
    credentials: true,
    methods: ["GET", "HEAD", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
  });
  await app.register(rateLimit, { max: 120, timeWindow: "1 minute" });
  await app.register(swagger, {
    openapi: {
      openapi: "3.1.0",
      info: { title: "Ateno China API", version: "0.1.0" },
      servers: [{ url: "/api/v1" }]
    }
  });
  if (config.NODE_ENV !== "production") {
    await app.register(swaggerUi, { routePrefix: "/docs" });
  }
  // Install authentication on the root instance. Registering authPlugin as a
  // sibling Fastify plugin encapsulates its onRequest hook, so it never runs
  // for the separately registered route plugins.
  await authPlugin(app);
  app.get("/api/v1/health", async () => ({ data: { status: "ok" } }));
  app.get("/api/v1/ready", async () => {
    await pool.query("SELECT 1");
    return { data: { status: "ready" } };
  });
  await app.register(authRoutes, { prefix: "/api/v1/auth" });
  await app.register(bookingRoutes, { prefix: "/api/v1" });
  await app.register(businessManagementRoutes, { prefix: "/api/v1" });
  await app.register(businessPostsRoutes, { prefix: "/api/v1" });
  await app.register(businessInventoryRoutes, { prefix: "/api/v1" });
  await app.register(businessAmapImportRoutes, { prefix: "/api/v1" });
  await app.register(couponRoutes, { prefix: "/api/v1" });
  await app.register(messagingRoutes, { prefix: "/api/v1" });
  await app.register(notificationRoutes, { prefix: "/api/v1" });
  await app.register(placeRoutes, { prefix: "/api/v1/places" });
  await app.register(platformAdminRoutes, { prefix: "/api/v1" });
  await app.register(reviewRoutes, { prefix: "/api/v1" });
  await app.register(scanSessionRoutes, { prefix: "/api/v1" });
  await app.register(catalogRoutes, { prefix: "/api/v1" });
  await app.register(directoryRoutes, { prefix: "/api/v1" });
  await app.register(discoveryEventsRoutes, { prefix: "/api/v1" });
  await app.register(businessSocialRoutes, { prefix: "/api/v1" });
  await app.register(mapRoutes, { prefix: "/api/v1" });
  await app.register(userRoutes, { prefix: "/api/v1" });
  await app.register(uploadRoutes, { prefix: "/api/v1" });
  await app.register(walletRoutes, { prefix: "/api/v1" });
  await app.register(publicShareRoutes, { prefix: "/api/v1" });

  app.setNotFoundHandler((request, reply) =>
    reply.code(404).send({
      error: { code: "ROUTE_NOT_FOUND", message: "Route was not found.", requestId: request.id }
    })
  );
  app.setErrorHandler((error, request, reply) => {
    const validation = error instanceof ZodError;
    const apiError =
      error instanceof ApiError ||
      (error instanceof Error &&
        error.name === "ApiError" &&
        typeof (error as { statusCode?: unknown }).statusCode === "number" &&
        typeof (error as { code?: unknown }).code === "string")
        ? (error as ApiError)
        : null;
    const statusCode = apiError?.statusCode ?? (validation ? 400 : 500);
    if (statusCode >= 500) request.log.error({ err: error }, "request failed");
    reply.code(statusCode).send({
      error: {
        code: apiError?.code ?? (validation ? "VALIDATION_ERROR" : "INTERNAL_ERROR"),
        message:
          apiError?.message ??
          (validation ? "Request validation failed." : "An internal error occurred."),
        requestId: request.id,
        ...(validation && config.NODE_ENV !== "production" ? { details: error.issues } : {}),
      },
    });
  });
  app.addHook("onClose", async () => pool.end());
  return app;
}
