import { isoDaysFromNow, type MockScanSession } from "../fixtures";
import type { MockHandler } from "../helpers";
import { mockState, readScanSession, writeScanSession } from "../state";

export const handleScan: MockHandler = ({ method, path, body, businessId }) => {
  if (method === "POST" && path === "/business/scan-sessions") {
    const session: MockScanSession = {
      id: `scan-session-${Date.now()}`,
      token: `preview-scan-token-${Date.now()}`,
      status: "OPEN",
      last_payload: null,
      last_scanned_at: null,
      expires_at: isoDaysFromNow(1),
      business_name: "Чайный дом Юйюань",
    };
    writeScanSession(session);
    return { ...session };
  }
  if (method === "GET" && path.startsWith("/business/scan-sessions/")) {
    const session = readScanSession();
    if (!session) {
      throw new Error("Scan session not found");
    }
    return { ...session };
  }
  if (method === "GET" && path.match(/^\/scan-sessions\/[^/]+$/)) {
    const token = decodeURIComponent(path.split("/")[2] ?? "");
    let session = readScanSession();
    // UI preview: allow opening the companion screen with a stable token.
    if (
      (!session || session.token !== token) &&
      (token === "preview-phone" || token.startsWith("preview-scan-token-"))
    ) {
      session = {
        id: "scan-session-preview",
        token,
        status: "OPEN",
        last_payload: null,
        last_scanned_at: null,
        expires_at: isoDaysFromNow(1),
        business_name: "Чайный дом Юйюань",
      };
      writeScanSession(session);
    }
    if (!session || session.token !== token) {
      throw new Error(
        "Ссылка недействительна или истекла. Создайте новую на компьютере.",
      );
    }
    return { ...session };
  }
  if (method === "POST" && path.match(/^\/scan-sessions\/[^/]+\/payload$/)) {
    const token = decodeURIComponent(path.split("/")[2] ?? "");
    const session = readScanSession();
    if (!session || session.token !== token) {
      throw new Error(
        "Ссылка недействительна или истекла. Создайте новую на компьютере.",
      );
    }
    if (session.status !== "OPEN") {
      throw new Error("Сессия закрыта. Создайте новую ссылку на компьютере.");
    }
    const payload = String(body.payload ?? "").trim();
    if (!payload) {
      throw new Error("Пустой код");
    }
    const next: MockScanSession = {
      ...session,
      last_payload: payload,
      last_scanned_at: new Date().toISOString(),
    };
    writeScanSession(next);
    return { ok: true, session: { ...next } };
  }

  if (method === "POST" && path === "/presence/heartbeat") {
    return { ok: true };
  }
  if (method === "POST" && path === "/web-push/subscribe") {
    return { ok: true };
  }

  if (method === "GET" && path.startsWith("/business-invitations/preview")) {
    return {
      businessName: "Чайный дом Юйюань",
      email: "invitee@preview.local",
      role: "staff",
    };
  }
  if (method === "POST" && path === "/business-invitations/accept") {
    return { businessId };
  }
  if (method === "POST" && path === "/businesses") {
    return { business: { id: businessId } };
  }
  if (method === "POST" && path === `/businesses/${businessId}/trial/start`) {
    if (!mockState.businessProfile.trialStartedAt) {
      mockState.businessProfile.trialStartedAt = new Date().toISOString();
      mockState.businessProfile.trialEndsAt = isoDaysFromNow(14);
      mockState.businessProfile.onboardingRequiredCompletedAt =
        mockState.businessProfile.trialStartedAt;
      return {
        started: true,
        trialStartedAt: mockState.businessProfile.trialStartedAt,
        trialEndsAt: mockState.businessProfile.trialEndsAt,
        onboardingRequiredCompletedAt:
          mockState.businessProfile.onboardingRequiredCompletedAt,
      };
    }
    return {
      started: false,
      trialStartedAt: mockState.businessProfile.trialStartedAt,
      trialEndsAt: mockState.businessProfile.trialEndsAt,
      onboardingRequiredCompletedAt:
        mockState.businessProfile.onboardingRequiredCompletedAt,
    };
  }

  return undefined;
};
