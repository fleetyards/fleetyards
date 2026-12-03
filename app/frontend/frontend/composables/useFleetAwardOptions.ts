import { useI18n } from "@/shared/composables/useI18n";
import {
  useFleetAwards,
  useFleetAwardTracks,
  type FilterOption,
  type FleetAward,
} from "@/services/fyApi";
import type { MaybeRefOrGetter } from "vue";

// The fleet's awards as select options, grouped the way the settings page
// lists them: each kind, and each rank track on its own.
export const useFleetAwardOptions = (
  fleetSlug: MaybeRefOrGetter<string>,
  enabled: MaybeRefOrGetter<boolean> = true,
) => {
  const { t } = useI18n();

  const { data: awardsData, isLoading } = useFleetAwards(fleetSlug, {
    query: { enabled },
  });

  const { data: tracksData } = useFleetAwardTracks(fleetSlug, {
    query: { enabled },
  });

  const awards = computed<FleetAward[]>(() => awardsData.value?.items ?? []);

  const trackNames = computed(
    () =>
      new Map(
        (tracksData.value?.items ?? []).map((track) => [track.id, track.name]),
      ),
  );

  const categoryFor = (award: FleetAward) =>
    award.trackId
      ? (trackNames.value.get(award.trackId) ?? t("fleetAwards.labels.tracks"))
      : t(`fleetAwards.labels.kindsPlural.${award.kind}`);

  const options = computed<FilterOption[]>(() =>
    awards.value.map((award) => ({
      label: award.name,
      value: award.id,
      category: categoryFor(award),
    })),
  );

  return { awards, options, isLoading, trackNames };
};
