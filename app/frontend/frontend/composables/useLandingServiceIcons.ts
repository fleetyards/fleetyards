import { type LandingServiceEnum, useLandingServices } from "@/services/fyApi";
import { useI18n } from "@/shared/composables/useI18n";
import {
  LANDING_SERVICE_ORDER,
  type LandingServiceIcon,
  landingServiceLabel,
} from "@/shared/utils/LandingServices";

// The game's icon for each service, fetched once: four rows that only change
// with an export.
export const useLandingServiceIcons = () => {
  const { t } = useI18n();

  const { data } = useLandingServices({
    query: { staleTime: Infinity, gcTime: Infinity },
  });

  const urls = computed(
    () =>
      new Map(
        (data.value ?? []).map((service) => [service.key, service.icon?.url]),
      ),
  );

  const iconsFor = (
    services?: LandingServiceEnum[] | null,
  ): LandingServiceIcon[] =>
    LANDING_SERVICE_ORDER.filter((key) => services?.includes(key)).map(
      (key) => ({
        key,
        label: landingServiceLabel(key, t),
        url: urls.value.get(key),
      }),
    );

  // As few icons as tell the services: both fuels as one refuel, as the
  // site's one-line summary has them.
  const compactIconsFor = (
    services?: LandingServiceEnum[] | null,
  ): LandingServiceIcon[] => {
    const icons = iconsFor(services);
    const quantum = icons.find((icon) => icon.key === "quantum_refuel");
    const hydrogen = icons.find((icon) => icon.key === "hydrogen_refuel");

    if (!quantum || !hydrogen) return icons;

    return icons
      .filter((icon) => icon !== quantum)
      .map((icon) =>
        icon === hydrogen
          ? { ...icon, label: t("model.landingService.refuel") }
          : icon,
      );
  };

  const options = computed(() =>
    iconsFor(LANDING_SERVICE_ORDER).map((service) => ({
      value: service.key,
      label: service.label,
      icon: service.url,
    })),
  );

  return { iconsFor, compactIconsFor, options };
};
