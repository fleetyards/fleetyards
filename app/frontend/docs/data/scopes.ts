export interface OauthScope {
  name: string;
  label: string;
  description: string;
  default?: boolean;
}

// Mirrors the scopes in config/initializers/doorkeeper.rb, labelled as the
// consent screen labels them.
export const OAUTH_SCOPES: OauthScope[] = [
  {
    name: "public",
    label: "Public Access",
    description: "Public data, read on the user's behalf.",
    default: true,
  },
  {
    name: "profile:read",
    label: "Read Profile",
    description: "The account's username, avatar and profile details.",
    default: true,
  },
  {
    name: "profile:write",
    label: "Manage Profile",
    description: "Change the profile.",
  },
  {
    name: "hangar",
    label: "Full Hangar Access",
    description: "Read and change the hangar.",
  },
  {
    name: "hangar:read",
    label: "Read Hangar",
    description: "Ships, loadouts, the log and where ships are parked.",
  },
  {
    name: "hangar:write",
    label: "Manage Hangar",
    description: "Add, change and remove ships.",
  },
  {
    name: "fleet",
    label: "Full Fleet Access",
    description: "Read and manage the user's fleets.",
  },
  {
    name: "fleet:read",
    label: "Read Fleet",
    description: "The fleets the user belongs to and their members.",
  },
  {
    name: "fleet:write",
    label: "Manage Fleet",
    description: "Act in fleets as far as the user's role allows.",
  },
  {
    name: "game:write",
    label: "Write game sessions and ship locations",
    description: "Upload flights read from the game through the Game Sync API.",
  },
  {
    name: "game:wallet",
    label: "Read aUEC balance from the game",
    description: "Store and read back the in-game aUEC balance.",
  },
  {
    name: "game:contract",
    label: "Read tracked contract from the game",
    description: "Store and read back the contract the player tracks.",
  },
  {
    name: "game:live",
    label:
      "Share your live in-game status with squads you join and with the squads of fleet events you are confirmed for",
    description:
      "Join squads, list the fleet events that have one, and send live vitals over the SquadStatusChannel.",
  },
  {
    name: "game:enemies",
    label: "Read and change your kill-on-sight list",
    description:
      "Read, add, annotate and remove the players on the user's private list.",
  },
  {
    name: "game:beacons",
    label: "Send beacons to your squad, fleets and friends, and answer theirs",
    description:
      "Call for help with the player's place in game and an optional reward, and see and answer the beacons of their squad, fleets and friends.",
  },
  {
    name: "game:markers",
    label:
      "Keep the places you marked in game, and share them with your squad, friends and fleets",
    description:
      "Read, save and remove the user's in-game markers with their exact position, share single ones with their squad, friends and fleets, and see those others share with them.",
  },
  {
    name: "openid",
    label: "Authenticate your account",
    description: "Sign in with FleetYards.net: an ID token and /userinfo.",
  },
];
