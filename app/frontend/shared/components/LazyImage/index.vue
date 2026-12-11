<script lang="ts">
export default {
  name: "LazyImage",
};
</script>

<script lang="ts" setup>
import { v4 as uuidv4 } from "uuid";
import { RouteLocationRaw } from "vue-router";
import { LazyImageVariantsEnum } from "@/shared/components/LazyImage/types";
import { useLazyLoad } from "@/shared/composables/useLazyLoad";
import placeholderImage from "@/images/fallback/store_image.webp";

export type Props = {
  src?: string;
  alt?: string;
  href?: string;
  to?: RouteLocationRaw;
  variant?: LazyImageVariantsEnum;
  shadow?: boolean;
  width?: number;
  height?: number;
  caption?: string;
  transparent?: boolean;
  gallery?: boolean;
};

const props = withDefaults(defineProps<Props>(), {
  src: undefined,
  alt: "image",
  href: undefined,
  to: undefined,
  variant: undefined,
  shadow: false,
  width: undefined,
  height: undefined,
  caption: undefined,
  transparent: false,
  gallery: false,
});

const emit = defineEmits<{
  loaded: [];
}>();

const uuid = ref<string>(uuidv4());

onMounted(() => {
  uuid.value = uuidv4();
});

const imageSrc = computed(() => {
  return props.src || placeholderImage;
});

const wrapperEl = ref<HTMLElement | null>(null);
const wrapperRef = ref<HTMLElement | ComponentPublicInstance | null>(null);

watch(wrapperRef, (value) => {
  if (value) {
    wrapperEl.value = value instanceof HTMLElement ? value : value.$el;
  }
});

const { loadedSrc, isLoaded, hasError } = useLazyLoad(wrapperEl, imageSrc);

watch(
  isLoaded,
  (loaded) => {
    if (loaded) emit("loaded");
  },
  { immediate: true },
);

const errorSrc = computed(() => {
  return placeholderImage;
});

const componentType = computed(() => {
  if (props.to) {
    return "router-link";
  }
  // An anchor without an href is not a link, and its label is prohibited.
  if (props.href || props.gallery) {
    return "a";
  }
  return "div";
});

const componentProps = computed(() => {
  if (props.to) {
    return {
      to: props.to,
    };
  } else if (componentType.value === "div") {
    return {};
  } else {
    return {
      href: props.href,
      target: "_blank",
      "data-pswp-src": props.href,
      "data-pswp-width": props.width,
      "data-pswp-height": props.height,
      "data-pswp-cropped": true,
    };
  }
});

const cssClasses = computed(() => {
  return {
    [`lazy-image--${props.variant}`]: !!props.variant,
    "lazy-image--shadow": props.shadow,
    "gallery-image": props.gallery || !!props.href,
    "lazy-image--transparent": props.transparent,
  };
});
</script>

<template>
  <component
    :is="componentType"
    :key="`${imageSrc}-${uuid}`"
    ref="wrapperRef"
    v-bind="componentProps"
    class="lazy-image"
    :class="cssClasses"
  >
    <div v-if="!isLoaded && !hasError" class="lazy-image__skeleton" />
    <img
      v-if="isLoaded"
      :src="loadedSrc"
      :alt="alt"
      class="lazy-image__img lazy-image__img--fade-in"
    />
    <img
      v-else-if="hasError"
      :src="errorSrc"
      :alt="alt"
      class="lazy-image__img lazy-image__img--error"
    />
    <slot />
    <!-- eslint-disable-next-line vue/no-v-html -->
    <div v-if="caption" class="hidden-caption-content" v-html="caption" />
  </component>
</template>

<style lang="scss" scoped>
@import "index";
</style>
