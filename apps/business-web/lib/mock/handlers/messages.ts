import type { MockHandler } from "../helpers";
import { mockState } from "../state";

export const handleMessages: MockHandler = ({ method, path, body }) => {
  if (method === "GET" && path.startsWith("/business/conversations")) {
    if (path.endsWith("/messages")) {
      return mockState.messages;
    }
    return mockState.conversations;
  }
  if (method === "POST" && path === "/business/conversations") {
    const created = {
      id: `70000000-0000-4000-8000-${Date.now()}`,
      subject: String(body.subject ?? "Новый диалог"),
      category: String(body.category ?? "GENERAL"),
      status: "OPEN",
      unread_count: 0,
      last_message_at: new Date().toISOString(),
      customer_id: "00000000-0000-4000-8000-000000000099",
      kind: "CUSTOMER" as const,
      customer_name: "Preview Customer",
      counterpart_name: "Preview Customer",
      last_message: "",
      peer_online: false,
      peer_last_seen_at: new Date().toISOString(),
    };
    mockState.conversations = [created, ...mockState.conversations];
    return created;
  }
  if (method === "POST" && path.includes("/read")) {
    mockState.conversations = mockState.conversations.map((c) =>
      path.includes(c.id) ? { ...c, unread_count: 0 } : c,
    );
    return { ok: true };
  }
  if (method === "POST" && path.includes("/messages") && !path.includes("/attachments")) {
    const message = {
      id: `80000000-0000-4000-8000-${Date.now()}`,
      body: String(body.body ?? ""),
      sender_role: "BUSINESS",
      sent_at: new Date().toISOString(),
      sequence_number: mockState.messages.length + 1,
      attachments: [],
    };
    mockState.messages = [...mockState.messages, message];
    return message;
  }
  if (method === "PATCH" && path.includes("/messages/")) {
    const id = path.split("/").pop()!;
    mockState.messages = mockState.messages.map((m) =>
      m.id === id
        ? { ...m, body: body.body ?? m.body, edited_at: new Date().toISOString() }
        : m,
    );
    return { ok: true };
  }
  if (method === "DELETE" && path.includes("/messages/")) {
    const id = path.split("/").pop()!;
    mockState.messages = mockState.messages.filter((m) => m.id !== id);
    return { ok: true };
  }
  if (method === "POST" && path.includes("/attachments/presign")) {
    return {
      attachmentId: "att-preview-1",
      uploadUrl: "https://example.invalid/upload",
    };
  }
  if (method === "GET" && path.startsWith("/business/directory")) {
    const peers = [
      {
        id: "10000000-0000-4000-8000-000000000002",
        name: "Aurora Wellness",
        category: "Клиники",
        city: "Шанхай",
        peerRating: 4.5,
        peerReviewCount: 2,
        peerLikeCount: 5,
        rating: 4.6,
        reviewCount: 12,
        likeCount: 30,
        score: 16.2,
        hadB2bConversation: true,
      },
      {
        id: "10000000-0000-4000-8000-000000000003",
        name: "Sea Breeze Café",
        category: "Кафе",
        city: "Шэньчжэнь",
        peerRating: 0,
        peerReviewCount: 0,
        peerLikeCount: 0,
        rating: 4.5,
        reviewCount: 8,
        likeCount: 4,
        score: 7.4,
        hadB2bConversation: false,
      },
    ].sort((a, b) => b.score - a.score);
    return peers;
  }

  if (method === "GET" && path.match(/^\/business\/peers\/[^/]+\/like$/)) {
    return {
      liked: false,
      peerLikeCount: 5,
      peerRating: 4.5,
      peerReviewCount: 2,
    };
  }
  if (method === "PUT" && path.match(/^\/business\/peers\/[^/]+\/like$/)) {
    return { ok: true };
  }
  if (method === "DELETE" && path.match(/^\/business\/peers\/[^/]+\/like$/)) {
    return { ok: true };
  }
  if (method === "GET" && path.match(/^\/business\/peers\/[^/]+\/reviews$/)) {
    return {
      reviews: [
        {
          id: "peer-rev-1",
          rating: 5,
          body: "Надёжный партнёр по поставкам.",
          reviewer_business_name: "Чайный дом Юйюань",
          display_name: "Preview Owner",
          created_at: new Date().toISOString(),
        },
      ],
      mine: null,
    };
  }
  if (method === "POST" && path.match(/^\/business\/peers\/[^/]+\/reviews$/)) {
    return {
      id: `peer-rev-${Date.now()}`,
      rating: body.rating ?? 5,
      body: body.body ?? null,
    };
  }

  return undefined;
};
