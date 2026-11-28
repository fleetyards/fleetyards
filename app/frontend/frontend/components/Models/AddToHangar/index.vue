<script lang="ts">
export default {
  name: "AddToHangar",
};
</script>

<script lang="ts" setup>
import Btn from "@/shared/components/base/Btn/index.vue";
import type { Model } from "@/services/fyApi";
import { useSessionStore } from "@/frontend/stores/session";
import { useHangarStore } from "@/frontend/stores/hangar";
import { useWishlistStore } from "@/frontend/stores/wishlist";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import {
  BtnSizesEnum,
  BtnVariantsEnum,
} from "@/shared/components/base/Btn/types";

type Props = {
  model: Model;
  variant?: "default" | "panel" | "menu";
  label?: boolean;
  // To match the buttons beside it; the variant decides otherwise.
  size?: BtnSizesEnum;
};

const props = withDefaults(defineProps<Props>(), {
  variant: "default",
});

const { t } = useI18n();

const { displayWarning } = useAppNotifications();

const sessionStore = useSessionStore();

const hangarStore = useHangarStore();

const wishlistStore = useWishlistStore();

// Both lists are persisted, so a session that ended without a logout leaves
// the previous account's ships behind for whoever opens the page next.
const inHangar = computed(() => {
  if (!sessionStore.isAuthenticated) return false;

  return !!(hangarStore.ships || []).find((item) => item === props.model.slug);
});

const onWishlist = computed(() => {
  if (!sessionStore.isAuthenticated) return false;

  return !!(wishlistStore.ships || []).find(
    (item) => item === props.model.slug,
  );
});

const btnVariant = computed(() => {
  if (["panel", "menu"].includes(props.variant)) {
    return BtnVariantsEnum.BARE;
  }

  return BtnVariantsEnum.SOLID;
});

const btnSize = computed(() => {
  if (props.size) return props.size;

  if (["panel", "menu"].includes(props.variant)) {
    return BtnSizesEnum.SM;
  }

  return BtnSizesEnum.MD;
});

const comlink = useComlink();

const add = async () => {
  if (!sessionStore.isAuthenticated) {
    displayWarning({
      component: () =>
        import("@/frontend/components/Models/AddToHangar/Notifications/AccountRequired/index.vue"),
      text: t("messages.error.hangar.accountRequired"),
    });

    return;
  }

  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Models/AddToHangar/Modal/index.vue"),
    props: {
      model: props.model,
    },
  });
};
</script>

<template>
  <Btn
    v-if="model.playerOwnable"
    :key="`add-to-hangar-${model.slug}`"
    v-tooltip.bottom="t('actions.addToHangar')"
    :aria-label="label ? undefined : t('actions.addToHangar')"
    :variant="btnVariant"
    :size="btnSize"
    data-test="add-to-hangar"
    @click="add"
  >
    <i v-if="inHangar || onWishlist" class="fa fa-bookmark" />
    <i v-else class="fa-light fa-bookmark" />
    <slot name="label">
      <span v-if="label">{{ t("labels.addToHangar") }}</span>
    </slot>
  </Btn>
</template>
