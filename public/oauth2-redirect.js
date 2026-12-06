if (window.opener) {
  window.opener.postMessage(
    { type: "fleetyards-oauth2-redirect", search: window.location.search },
    window.location.origin,
  );
  window.close();
}
