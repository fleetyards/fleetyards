<script lang="ts">
export default {
  name: "AppNavigationAccountMenu",
};
</script>

<script lang="ts" setup>
import { storeToRefs } from "pinia";
import NavMenu from "@/shared/components/AppNavigation/NavMenu/index.vue";
import NavMenuItem from "@/shared/components/AppNavigation/NavMenu/Item/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useSessionStore } from "@/frontend/stores/session";
import { useNavContextStore } from "@/frontend/stores/navContext";
import { usePendingFriendRequests } from "@/frontend/composables/usePendingFriendRequests";
import { useFeedback } from "@/frontend/composables/useFeedback";
import {
  useCart,
  useNotificationsUnreadCount as useNotificationsUnreadCountQuery,
} from "@/services/fyApi";
import rsiLogo from "@/images/rsi_logo.png";

type Props = {
  showInstall?: boolean;
};

withDefaults(defineProps<Props>(), {
  showInstall: false,
});

const emit = defineEmits<{
  install: [];
}>();

const { t } = useI18n();

const router = useRouter();

const route = useRoute();

const sessionStore = useSessionStore();

const { currentUser } = storeToRefs(sessionStore);

const { openFeedback } = useFeedback();

// The cable subscription in `useUpdates` invalidates this on every arriving
// notification; the interval only covers what expired or was read elsewhere.
const { data: unreadCount } = useNotificationsUnreadCountQuery({
  query: { refetchInterval: 60_000 },
});

const unread = computed(() => unreadCount.value?.count || 0);

const { count: pendingFriendRequests } = usePendingFriendRequests();

// The number on the avatar is unread notifications alone, so it reads the same
// as the notifications row. A request already arrives as a notification, but
// one turned off in the app arrives read; a dot marks a waiting request while
// nothing is unread, so it still shows while the menu is shut. A full cart
// wants nobody's attention and keeps its count on its own row.
const unreadLabel = computed(() =>
  unread.value > 99 ? "99+" : String(unread.value),
);

const showFriendRequestDot = computed(
  () => !unread.value && pendingFriendRequests.value > 0,
);

// Shares the cart page's query, so an edit there or an item added from a
// catalogue moves the count without a request of its own.
const { data: cart } = useCart();

const cartCount = computed(() => cart.value?.totals.quantity || 0);

const friendsActive = computed(() =>
  String(route.name ?? "").startsWith("friends"),
);

const settingsActive = computed(() =>
  String(route.name ?? "").startsWith("settings"),
);

const navContextStore = useNavContextStore();

const logout = () => {
  // The next account to sign in on this browser starts in its own hangar.
  navContextStore.$reset();
  void sessionStore.logout();
  void router.replace({ name: "login" });
};
</script>

<template>
  <NavMenu v-if="currentUser" placement="up" data-test="user-menu">
    <template #trigger="{ slim }">
      <span class="account-menu__avatar">
        <img
          v-if="currentUser.shownAvatar?.smallUrl"
          :src="currentUser.shownAvatar.smallUrl"
          alt=""
        />
        <span v-else class="account-menu__initial" aria-hidden="true">
          {{ currentUser.username.charAt(0) }}
        </span>
        <span
          v-if="unread"
          class="account-menu__badge"
          aria-hidden="true"
          data-test="user-menu-badge"
        >
          {{ unreadLabel }}
        </span>
        <span
          v-else-if="showFriendRequestDot"
          class="account-menu__badge account-menu__badge-dot"
          aria-hidden="true"
          data-test="user-menu-friend-requests"
        />
      </span>
      <span class="sr-only">{{ t("nav.account.menu") }}:</span>
      <span class="account-menu__name" :class="{ 'sr-only': slim }">
        {{ currentUser.username }}
      </span>
      <span v-if="unread" class="sr-only">
        ({{ t("nav.account.unread", { count: unread }) }})
      </span>
      <span v-if="showFriendRequestDot" class="sr-only">
        ({{
          t("nav.account.friendRequests", { count: pendingFriendRequests })
        }})
      </span>
      <i
        v-if="!slim"
        class="account-menu__chevron fa-light fa-chevron-up"
        aria-hidden="true"
      />
    </template>

    <NavMenuItem
      :to="{ name: 'notifications' }"
      :label="t('nav.notifications')"
      icon="fa-light fa-bell"
      :badge="unread"
      :active="route.name === 'notifications'"
      data-test="nav-notifications"
    />
    <NavMenuItem
      :to="{ name: 'friends' }"
      :label="t('nav.friends')"
      icon="fa-light fa-user-group"
      :badge="pendingFriendRequests"
      :active="friendsActive"
      data-test="nav-friends"
    />
    <NavMenuItem
      :to="{ name: 'squad' }"
      :label="t('nav.squad')"
      icon="fa-light fa-heart-pulse"
      :active="route.name === 'squad'"
      data-test="nav-squad"
    />
    <NavMenuItem
      :to="{ name: 'cart' }"
      :label="t('nav.cart')"
      icon="fa-light fa-cart-shopping"
      :count="cartCount"
      :active="route.name === 'cart'"
      data-test="cart-nav"
    />
    <NavMenuItem divider />
    <NavMenuItem
      :to="{ name: 'settings' }"
      :label="t('nav.settings.index')"
      icon="fa-light fa-cog"
      :active="settingsActive"
      data-test="nav-settings"
    />
    <NavMenuItem
      v-if="currentUser.rsiHandle"
      :href="`https://robertsspaceindustries.com/citizens/${currentUser.rsiHandle}`"
      :label="t('nav.rsiProfile')"
      :image="rsiLogo"
      data-test="nav-rsi-profile"
    />
    <NavMenuItem
      v-if="showInstall"
      :action="() => emit('install')"
      :label="t('nav.installApp')"
      icon="fa-light fa-mobile-screen"
      data-test="install-app"
    />
    <NavMenuItem
      :action="() => openFeedback()"
      :label="t('feedback.menu')"
      icon="fa-light fa-comment-lines"
      data-test="nav-feedback"
    />
    <NavMenuItem divider />
    <NavMenuItem
      :action="logout"
      :label="t('nav.logout')"
      icon="fa-light fa-sign-out"
      data-test="nav-logout"
    />
  </NavMenu>
</template>

<style lang="scss" scoped>
@import "index";
</style>
