export const REDIRECT_MESSAGE = "fleetyards-oauth2-redirect";

export const redirectUri = () =>
  `${window.location.origin}/oauth2-redirect.html`;

const base64Url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes))
    .replace(/\+/g, "-")
    .replace(/\//g, "_")
    .replace(/=+$/, "");

const randomString = () =>
  base64Url(crypto.getRandomValues(new Uint8Array(32)));

export const codeChallenge = async (verifier: string) =>
  base64Url(
    new Uint8Array(
      await crypto.subtle.digest("SHA-256", new TextEncoder().encode(verifier)),
    ),
  );

export interface AuthorizeOptions {
  authorizationUrl: string;
  tokenUrl: string;
  clientId: string;
  scopes: string[];
}

export const authorizeUrl = (
  options: AuthorizeOptions,
  state: string,
  challenge: string,
) => {
  const url = new URL(options.authorizationUrl);
  url.search = new URLSearchParams({
    response_type: "code",
    client_id: options.clientId,
    redirect_uri: redirectUri(),
    scope: options.scopes.join(" "),
    state,
    code_challenge: challenge,
    code_challenge_method: "S256",
  }).toString();
  return url.toString();
};

const waitForCode = (popup: Window, state: string) =>
  new Promise<string>((resolve, reject) => {
    const cleanup = () => {
      window.removeEventListener("message", onMessage);
      window.clearInterval(closedCheck);
    };

    const onMessage = (event: MessageEvent) => {
      if (event.origin !== window.location.origin) return;
      if (event.data?.type !== REDIRECT_MESSAGE) return;

      cleanup();
      const params = new URLSearchParams(event.data.search);
      if (params.get("state") !== state) {
        reject(new Error("The sign-in answered for another request."));
      } else if (params.get("error")) {
        reject(
          new Error(params.get("error_description") || params.get("error")!),
        );
      } else if (params.get("code")) {
        resolve(params.get("code")!);
      } else {
        reject(new Error("The sign-in returned no code."));
      }
    };

    const closedCheck = window.setInterval(() => {
      if (!popup.closed) return;
      cleanup();
      reject(new Error("The sign-in window was closed."));
    }, 500);

    window.addEventListener("message", onMessage);
  });

export const authorize = async (options: AuthorizeOptions) => {
  const state = randomString();
  const verifier = randomString();
  const popup = window.open(
    authorizeUrl(options, state, await codeChallenge(verifier)),
    "fleetyards-oauth",
    "popup,width=520,height=720",
  );
  if (!popup) throw new Error("The browser blocked the sign-in window.");

  const code = await waitForCode(popup, state);

  const response = await fetch(options.tokenUrl, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "authorization_code",
      code,
      redirect_uri: redirectUri(),
      client_id: options.clientId,
      code_verifier: verifier,
    }),
  });
  const body = await response.json().catch(() => ({}));
  if (!response.ok || !body.access_token) {
    throw new Error(
      body.error_description || "The token could not be fetched.",
    );
  }

  return body.access_token as string;
};
