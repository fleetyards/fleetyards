<script lang="ts">
export default {
  name: "FleetTaskForceReadout",
};
</script>

<script lang="ts" setup>
export type ReadoutItem = {
  key: string;
  label: string;
  value: number | string;
  icon?: string;
  warning?: boolean;
  danger?: boolean;
};

type Props = {
  items: ReadoutItem[];
};

defineProps<Props>();
</script>

<template>
  <dl class="readout">
    <div
      v-for="item in items"
      :key="item.key"
      class="readout__tile"
      :data-test="`readout-${item.key}`"
    >
      <i
        v-if="item.icon"
        :class="[
          item.icon,
          {
            'readout__icon--warning': item.warning,
            'readout__icon--danger': item.danger,
          },
        ]"
        class="readout__icon"
        aria-hidden="true"
      />
      <div class="readout__text">
        <dt class="readout__label">{{ item.label }}</dt>
        <dd class="readout__value">{{ item.value }}</dd>
      </div>
    </div>
  </dl>
</template>

<style lang="scss" scoped>
.readout {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
  gap: 12px;
  margin: 0;
}

.readout__tile {
  display: flex;
  align-items: center;
  gap: 16px;
  padding: 16px 18px;
  border: 1px solid var(--color-edge-soft);
  border-radius: 12px;
  background: var(--color-gray-black);
}

// Half strength, so the figure is read before the glyph.
.readout__icon {
  color: var(--color-primary);
  font-size: 30px;
  opacity: 0.5;
}

.readout__icon--warning {
  color: var(--color-warning);
}

.readout__icon--danger {
  color: var(--color-danger);
}

.readout__text {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.readout__label {
  color: var(--color-text-dim);
  font-family: "Orbitron", tahoma, sans-serif;
  font-size: 10px;
  letter-spacing: 0.16em;
  text-transform: uppercase;
}

.readout__value {
  margin: 0;
  color: var(--color-lifted);
  font-family: "Orbitron", tahoma, sans-serif;
  font-size: 24px;
}
</style>
