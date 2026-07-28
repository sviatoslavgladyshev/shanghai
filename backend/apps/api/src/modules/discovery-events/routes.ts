import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { recordDiscoveryEvents } from "../../lib/discovery-engagement.js";

const eventSchema = z.object({
  businessId: z.string().uuid(),
  eventType: z.enum([
    "impression",
    "click",
    "favorite",
    "like",
    "review",
    "booking_start",
    "message_start",
  ]),
  surface: z.string().trim().min(1).max(64).optional(),
  sessionId: z.string().trim().min(1).max(128).optional(),
});

export async function discoveryEventsRoutes(app: FastifyInstance) {
  app.post("/events/batch", async (request, reply) => {
    const body = z
      .object({
        events: z.array(eventSchema).min(1).max(50),
      })
      .parse(request.body);

    const userId = request.auth?.sub ?? null;
    const accepted = await recordDiscoveryEvents(
      body.events.map((event) => ({
        businessId: event.businessId,
        eventType: event.eventType,
        surface: event.surface,
        sessionId: event.sessionId,
        userId,
      })),
    );

    return reply.code(202).send({ data: { accepted } });
  });
}
