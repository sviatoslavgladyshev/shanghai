import { beforeEach, describe, expect, it, vi } from "vitest";

const mocks = vi.hoisted(() => ({
  create: vi.fn(),
  verify: vi.fn(),
}));
vi.mock("aws-jwt-verify", () => ({
  CognitoJwtVerifier: {
    create: mocks.create.mockReturnValue({ verify: mocks.verify }),
  },
}));
vi.mock("../config.js", () => ({
  config: { COGNITO_USER_POOL_ID: "ap-east-1_8ucf69Kkb" },
  cognitoClientIds: ["51nk7i0fmj05n5uddfb6q3o3s3"],
}));

describe("Cognito access-token verifier", () => {
  beforeEach(() => mocks.verify.mockReset());
  it("is configured for the production issuer pool, web client and access tokens", async () => {
    await import("./tokens.js");
    expect(mocks.create).toHaveBeenCalledWith({
      userPoolId: "ap-east-1_8ucf69Kkb",
      tokenUse: "access",
      clientId: ["51nk7i0fmj05n5uddfb6q3o3s3"],
    });
  });
  it("accepts a valid web-client access token", async () => {
    mocks.verify.mockResolvedValue({
      sub: "user-id", username: "user@example.com",
      client_id: "51nk7i0fmj05n5uddfb6q3o3s3",
    });
    const { verifyCognitoAccessToken } = await import("./tokens.js");
    await expect(verifyCognitoAccessToken("valid-access")).resolves.toEqual({
      sub: "user-id", username: "user@example.com",
      clientId: "51nk7i0fmj05n5uddfb6q3o3s3",
    });
  });
  it("rejects ID tokens by configuring tokenUse exclusively as access", () => {
    expect(mocks.create.mock.calls[0]?.[0].tokenUse).toBe("access");
  });
  it("rejects wrong-client tokens by constraining the accepted client IDs", () => {
    expect(mocks.create.mock.calls[0]?.[0].clientId).toEqual([
      "51nk7i0fmj05n5uddfb6q3o3s3",
    ]);
  });
});
