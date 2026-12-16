import { defineStore } from "pinia";
import type { CraftedPart } from "@/frontend/composables/craftedComponent";
import type { FittingKnowledge } from "@/frontend/composables/useComponentFitting";

// The ship page's query that asks for the kept fitting back.
export const LOADOUT_DRAFT_QUERY = "draft";

export type LoadoutDraft = {
  fittedModules: Record<string, string>;
  fittedComponents: Record<string, string>;
  craftedComponents: Record<string, CraftedPart>;
  known?: FittingKnowledge;
};

type LoadoutDraftState = {
  modelSlug?: string;
  draft?: LoadoutDraft;
};

/**
 * A fitting picked on a ship's page before signing in, kept for the session so
 * the page can offer it for saving once the reader is back.
 */
export const useLoadoutDraftStore = defineStore("loadoutDraft", {
  state: (): LoadoutDraftState => ({
    modelSlug: undefined,
    draft: undefined,
  }),
  actions: {
    keep(modelSlug: string, draft: LoadoutDraft) {
      this.modelSlug = modelSlug;
      this.draft = draft;
    },
    // Handed out once: a reload after it was saved does not offer it again.
    take(modelSlug: string): LoadoutDraft | undefined {
      if (this.modelSlug !== modelSlug) return undefined;

      const { draft } = this;
      this.$reset();

      return draft;
    },
  },
  persist: {
    storage: sessionStorage,
  },
});
