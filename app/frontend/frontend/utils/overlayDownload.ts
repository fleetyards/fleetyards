export const OVERLAY_REPO_URL = "https://github.com/fleetyards/fy-overlay";

// GitHub answers this with the newest published release, so a release needs no
// change here. It leaves pre-releases out.
const LATEST_URL = `${OVERLAY_REPO_URL}/releases/latest/download`;

export type OverlaySystem = "windows" | "linux";

// The first file of a system is the one its download button offers.
export const OVERLAY_DOWNLOADS = [
  {
    name: "windows",
    system: "windows",
    label: "Windows",
    url: `${LATEST_URL}/Fleetyards-Overlay-Setup.exe`,
  },
  {
    name: "appimage",
    system: "linux",
    label: "Linux (AppImage)",
    url: `${LATEST_URL}/Fleetyards-Overlay.AppImage`,
  },
  {
    name: "deb",
    system: "linux",
    label: "Linux (.deb)",
    url: `${LATEST_URL}/Fleetyards-Overlay.deb`,
  },
  {
    name: "rpm",
    system: "linux",
    label: "Linux (.rpm)",
    url: `${LATEST_URL}/Fleetyards-Overlay.rpm`,
  },
] as const;

// Android names Linux too, but the overlay doesn't run there. Everything that
// isn't a Linux desktop gets the Windows installer, which most players need.
export const overlaySystem = (
  userAgent: string = navigator.userAgent,
): OverlaySystem =>
  /Linux/i.test(userAgent) && !/Android/i.test(userAgent) ? "linux" : "windows";

export const OVERLAY_RELEASES_URL = `${OVERLAY_REPO_URL}/releases`;

export const OVERLAY_ISSUES_URL = `${OVERLAY_REPO_URL}/issues`;
