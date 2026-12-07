import { useMobile } from "@/shared/composables/useMobile";
import { useWebpCheck } from "@/shared/composables/useWebpCheck";
import fallbackImageJpg from "@/images/fallback/store_image.jpg";
import fallbackImage from "@/images/fallback/store_image.webp";

interface StoreImage {
  mediumUrl?: string | null;
  largeUrl?: string | null;
}

// The smaller picture on a phone, the larger one otherwise, and a fallback in
// the format the browser can read.
export const useStoreImageUrl = () => {
  const mobile = useMobile();

  const { supported: webpSupported } = useWebpCheck();

  return (image?: StoreImage | null) => {
    if (mobile.value && image?.mediumUrl) return image.mediumUrl;

    if (image?.largeUrl) return image.largeUrl;

    return webpSupported.value ? fallbackImage : fallbackImageJpg;
  };
};
