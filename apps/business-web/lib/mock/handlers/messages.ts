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
    const attachmentIds = Array.isArray(body.attachmentIds) ? body.attachmentIds : [];
    const message = {
      id: `80000000-0000-4000-8000-${Date.now()}`,
      body: String(body.body ?? ""),
      sender_role: "BUSINESS",
      sent_at: new Date().toISOString(),
      sequence_number: mockState.messages.length + 1,
      message_type: body.messageType ?? "TEXT",
      attachments: attachmentIds.map((id: string, index: number) => ({
        id,
        file_name: `attachment-${index + 1}`,
        mime_type:
          body.messageType === "VOICE"
            ? "audio/webm"
            : body.messageType === "IMAGE"
              ? "image/jpeg"
              : body.messageType === "VIDEO"
                ? "video/mp4"
                : "application/pdf",
        size_bytes: 1024,
        download_url:
          body.messageType === "IMAGE"
            ? "https://picsum.photos/seed/chat/240/320"
            : undefined,
      })),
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
    const attachmentId = `att-preview-${Date.now()}`;
    return {
      attachmentId,
      uploadUrl: `mock://upload/${attachmentId}`,
    };
  }
  if (method === "POST" && path.includes("/typing")) {
    return { typing: Boolean(body.typing) };
  }
  if (
    (method === "POST" || method === "DELETE") &&
    (path.includes("/pin") ||
      path.includes("/archive") ||
      path.includes("/unarchive") ||
      path.includes("/hide"))
  ) {
    const idMatch = path.match(/conversations\/([^/]+)/);
    const id = idMatch?.[1];
    if (id && path.includes("/hide")) {
      mockState.conversations = mockState.conversations.filter((c) => c.id !== id);
    }
    if (id && path.includes("/pin")) {
      mockState.conversations = mockState.conversations.map((c) =>
        c.id === id ? { ...c, pinned: method === "POST", pinned_at: method === "POST" ? new Date().toISOString() : null } : c,
      );
    }
    if (id && (path.includes("/archive") || path.includes("/unarchive"))) {
      const archived = path.includes("/archive") && !path.includes("/unarchive");
      mockState.conversations = mockState.conversations
        .map((c) =>
          c.id === id
            ? { ...c, archived, archived_at: archived ? new Date().toISOString() : null }
            : c,
        )
        .filter((c) => !c.archived);
    }
    return { ok: true };
  }
  if (method === "GET" && path.match(/\/business\/conversations\/[^/]+$/) && !path.endsWith("/messages")) {
    const id = path.split("/").pop();
    const row = mockState.conversations.find((c) => c.id === id);
    return row ? { ...row, peer_typing: false } : mockState.conversations[0];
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
