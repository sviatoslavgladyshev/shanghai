import type { FastifyInstance } from "fastify";
import { config } from "../../config.js";

/**
 * Public consumer map config for Flutter (AMap JS WebView).
 * Does not expose AMAP_SERVER_KEY.
 */
export async function mapRoutes(app: FastifyInstance) {
  app.get("/map/config", async () => {
    const webKey = config.AMAP_WEB_KEY?.trim() || null;
    const securityCode = config.AMAP_SECURITY_CODE?.trim() || null;
    return {
      data: {
        enabled: Boolean(webKey && securityCode),
        webKey,
        securityCode,
      },
    };
  });
}
