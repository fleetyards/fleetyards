import { defineStore } from "pinia";
import type { CraftedPart } from "@/frontend/composables/craftedComponent";
import type { FittingKnowledge } from "@/frontend/composables/useComponentFitting";

// Long enough to sign up and confirm by mail, short enough that a fitting
// left behind does not open on a visit weeks later.
const KEPT_FOR_MS = 24 * 60 * 60 * 1000;

export type LoadoutDraft = {
  name?: string;
  fittedModules: Record<string, string>;
  fittedComponents: Record<string, string>;
  craftedComponents: Record<string, CraftedPart>;
  paintId?: string;
  known?: FittingKnowledge;
};

type LoadoutDraftState = {
  modelSlug?: string;
  draft?: LoadoutDraft;
  keptAt?: number;
};

/**
 * A fitting picked on a ship's page before signing in, kept so the page can
 * offer it for saving once the reader is back and signed in.
 */
export const useLoadoutDraftStore = defineStore("loadoutDraft", {
  state: (): LoadoutDraftState => ({
    modelSlug: undefined,
    draft: undefined,
    keptAt: undefined,
  }),
  actions: {
    keep(modelSlug: string, draft: LoadoutDraft) {
      this.modelSlug = modelSlug;
      this.draft = draft;
      this.keptAt = Date.now();
    },
    // Handed out once: a reload after it was saved does not offer it again.
    take(modelSlug: string): LoadoutDraft | undefined {
      if (this.modelSlug !== modelSlug) return undefined;

      const { draft, keptAt } = this;
      this.$reset();

      return keptAt && Date.now() - keptAt < KEPT_FOR_MS ? draft : undefined;
    },
  },
  // Kept across tabs: a reader who signs up confirms by mail, often in a new
  // one.
  persist: true,
});
