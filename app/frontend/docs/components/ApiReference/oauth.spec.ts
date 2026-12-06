import { describe, expect, it } from "vitest";
import { authorizeUrl, codeChallenge, redirectUri } from "./oauth";

describe("codeChallenge", () => {
  it("hashes the verifier with SHA-256 as unpadded base64url", async () => {
    // The example pair from RFC 7636, appendix B.
    expect(
      await codeChallenge("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"),
    ).toBe("E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM");
  });
});

describe("authorizeUrl", () => {
  it("asks for a code with PKCE and comes back to the docs", () => {
    const url = new URL(
      authorizeUrl(
        {
          authorizationUrl: "https://fleetyards.net/oauth/authorize",
          tokenUrl: "https://fleetyards.net/oauth/token",
          clientId: "client",
          scopes: ["hangar:read", "openid"],
        },
        "state-1",
        "challenge-1",
      ),
    );

    expect(url.origin + url.pathname).toBe(
      "https://fleetyards.net/oauth/authorize",
    );
    expect(Object.fromEntries(url.searchParams)).toEqual({
      response_type: "code",
      client_id: "client",
      redirect_uri: redirectUri(),
      scope: "hangar:read openid",
      state: "state-1",
      code_challenge: "challenge-1",
      code_challenge_method: "S256",
    });
  });
});
