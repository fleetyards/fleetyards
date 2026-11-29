// Where a ship's 3D model starts on a page's stage, in the viewer's degrees
// from +Z: ahead on its port side, the direction of the ship's angled render,
// framed at the zoom the viewer's own side-on start gives. Shared by the ship
// page and a hangar vehicle's page, so both open on the same view.
export const STAGE_AZIMUTH = -135;
export const STAGE_FRAMING_AZIMUTH = -90;

// The loadout holo also looks down on the ship, as the angled render does, so
// the parts on its back show; raised along the orbit, it keeps its zoom.
export const LOADOUT_ELEVATION = 35;
