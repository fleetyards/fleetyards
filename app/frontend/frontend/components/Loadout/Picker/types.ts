import type { CompareDeltaTone } from "@/frontend/components/Compare/delta";

// One candidate for a socket, as plain data: the caller turns its own records
// (modules, weapons, ...) into these, so the picker never learns what it holds.
export interface LoadoutPickerOption {
  id: string;
  name: string;
  image?: string;
  manufacturer?: string;
  description?: string;
  // How it was crafted, where it is no part off the shelf.
  crafted?: string;
  owned?: boolean;
  // How many are owned, and where; a caller that cannot tell leaves both out.
  ownedCount?: number;
  places?: { name: string; count: number }[];
  stock?: boolean;
  // What the option brings, already formatted.
  figure?: string;
  // What fitting it changes against what the socket holds now.
  delta?: { label: string; tone: CompareDeltaTone };
  // A value per sort key the caller offers; options without one sort last.
  sortValues?: Record<string, number>;
  // A value per filter the caller offers, such as a weapon's type or a grade.
  facets?: Record<string, string | undefined>;
  // Shown but not pickable, and why: a module still in concept.
  unavailable?: string;
}

// A filter the caller offers over its options' `facets`, shown behind the
// picker's filter button as a chip per value.
export interface LoadoutPickerFacet {
  key: string;
  label: string;
}

export interface LoadoutPickerSort {
  key: string;
  label: string;
  // Highest first unless the caller says otherwise, when it is the default
  // sort: most of what a ship is fitted for reads better larger.
  ascending?: boolean;
}
