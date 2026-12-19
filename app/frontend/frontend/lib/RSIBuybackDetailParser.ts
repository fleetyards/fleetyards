import { readInsurance } from "@/frontend/lib/rsiInsurance";

// `cents` is the page's price in `currency`, the account's currency with tax as
// RSI applies it; see `toUsdCents` for RSI's own USD figure.
export type RSIBuybackDetail = {
  cents?: number;
  currency?: string;
  insuranceMonths?: number;
  lifetimeInsurance: boolean;
  shipNames?: string[];
};

// "ship: Shiv Manufacturer: Grey's Market Focus: Heavy Fighter"
const SHIP_NAME = /^(?:ship:\s*)?(.+?)(?:\s*Manufacturer:.*)?$/i;

// RSI sells the MPUV as one hull, and the pledge's module says which of the
// game's three ships it is.
const MPUV_HULL = "MPUV";
const MPUV_VARIANTS = new Map([
  ["mpuv-1c module", "MPUV Cargo"],
  ["mpuv-1p module", "MPUV Personnel"],
  ["mpuv-1t module", "MPUV"],
]);

const resolveMpuvVariants = (shipNames: string[], items: string[]) => {
  const variants = items.flatMap(
    (item) => MPUV_VARIANTS.get(item.replaceAll("–", "-").toLowerCase()) ?? [],
  );

  return shipNames.map((name) =>
    name === MPUV_HULL ? (variants.shift() ?? name) : name,
  );
};

// The buy-back page of one pledge (`/pledge/buyback/<id>`). `undefined` when the
// HTML is not a pledge page at all, such as a login redirect or an error page.
// A pledge page without a readable price still answers, with its insurance, so
// that pledge is not asked about on every sync.
export const extractBuybackDetail = (
  html: string,
): RSIBuybackDetail | undefined => {
  const htmlDoc = new DOMParser().parseFromString(html, "text/html");

  const finalPrice = htmlDoc.querySelector<HTMLElement>("strong.final-price");

  if (!finalPrice && !htmlDoc.querySelector(".package-listing")) {
    return undefined;
  }

  const cents = Number.parseInt(finalPrice?.dataset.value || "", 10);
  const currency = finalPrice?.dataset.currency?.trim().toUpperCase();
  const priced =
    !Number.isNaN(cents) && !!currency && /^[A-Z]{3}$/.test(currency);

  const items = Array.from(
    htmlDoc.querySelectorAll(".package-listing.item li"),
  ).map((item) => item.textContent?.trim().replace(/\s+/g, " ") || "");

  // Without the listing a pack's ships are unknown, not none, so it is read
  // again on the next sync rather than stored as holding no ship.
  const shipListing = htmlDoc.querySelector(".package-listing.ship");
  const shipNames = Array.from(shipListing?.querySelectorAll("li") ?? [])
    .map((ship) => {
      const text = ship.textContent?.trim().replace(/\s+/g, " ") || "";

      return text.match(SHIP_NAME)?.[1]?.trim() || "";
    })
    .filter((name) => name.length > 0);

  const { lifetimeInsurance, insuranceMonths } = readInsurance(items);

  return {
    ...(priced ? { cents, currency } : {}),
    insuranceMonths,
    lifetimeInsurance,
    ...(shipListing
      ? { shipNames: resolveMpuvVariants(shipNames, items) }
      : {}),
  };
};
