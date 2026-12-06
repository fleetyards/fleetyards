import type { InjectionKey, Ref } from "vue";
import type { OpenApiSpec } from "@/docs/components/ApiReference/spec";

export interface ReferenceContext {
  spec: OpenApiSpec;
  server: string;
  token: Ref<string>;
}

export const referenceContextKey: InjectionKey<ReferenceContext> =
  Symbol("docsApiReference");

export const useReferenceContext = () => {
  const context = inject(referenceContextKey);
  if (!context) throw new Error("ApiReference context is missing");
  return context;
};
