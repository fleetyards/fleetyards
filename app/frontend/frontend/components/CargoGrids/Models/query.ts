import { ModelProductionStatusEnum, type ModelQuery } from "@/services/fyApi";

// Only flight-ready ships, and only ones with a grid to draw: the tool has
// nothing to show for a concept, and nothing at all for a hold the game files do
// not describe.
export const CARGO_GRID_MODELS_QUERY: ModelQuery = {
  withCargoGrids: true,
  productionStatusIn: [ModelProductionStatusEnum.FLIGHT_READY],
};
