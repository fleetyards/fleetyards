# Ping a Discord role when an event is published and when it starts

Working plan for #6793. Decisions live in the issue body. Deleted before the PR merges.

## Goal
The bot's published announcement and starting-soon reminder each ping a role: a fleet default from the Discord settings, overridable per event.

## What changed

### Phase 1 — Delivery
1. `ChannelPost#deliver(..., ping_role_id:)`: prefixes `<@&id>` and sets `allowed_mentions: {parse: [], roles: [id]}`; drops the ping when the role is not in the guild.
2. Thread `ping_role_id` through `EventMessage#run` → `EventAnnouncement#deliver`/`.enqueue` → `DeliverAnnouncementJob` (new trailing positional arg, default nil) → `AnnouncementTarget#deliver`.
3. The webhook fallback never pings: it may post into another server than the bound guild.
4. `EventPublished`/`EventReminder` resolve the role via `FleetEvent#discord_ping_role_id(:publish | :reminder)`.

### Phase 2 — Settings and event columns
1. Migration: `fleet_notification_settings.discord_publish_ping_role_id`, `discord_reminder_ping_role_id`; `fleet_events.discord_publish_ping` / `discord_reminder_ping` (`fleet` | `role` | `off`, default `fleet`) + `..._ping_role_id`.
2. Validation: snowflake format, not @everyone, role id required for `role`; settings columns join `DISCORD_ID_ATTRIBUTES`; a guild change resets event overrides to `fleet`.
3. API: settings input/response, event create/update input + response, `FleetEventPolicy` permits the ping fields only for `fleet:manage`, `fleet:events:manage`, `fleet:notifications:manage`; `FleetDiscordRolePolicy#index?` lets `fleet:events:manage` list roles.
4. `discord-status`: `pingOk`/`pingCode`/`pingDetail` for a role that is gone or cannot be mentioned by the bot (not mentionable and no Mention Everyone).

### Phase 3 — Frontend
1. Discord settings: "Pings" section with two `DiscordRoleSelect`s + status warning.
2. Event editor (signup tab): per-message select fleet default / role / off, shown when Discord is configured and the viewer may set pings.
3. Locales: all 7, by hand.

## Intent Verification

- [ ] Published announcement in the bot channel pings the resolved role, and only that role
- [ ] Starting-soon reminder pings the resolved reminder role
- [ ] Per-event `off` sends no ping; `role` overrides the default
- [ ] Webhook posts and the weekly digest never ping
- [ ] An event editor without the ping privilege cannot set the fields

## Key files

| File | Role |
|------|------|
| `lib/discord/channel_post.rb` | Payload + allowed_mentions |
| `lib/discord/announcement_target.rb` | Target fan-out |
| `app/jobs/discord/deliver_announcement_job.rb` | Positional args |
| `lib/discord/event_published.rb`, `event_reminder.rb`, `event_message.rb` | Messages |
| `app/models/fleet_notification_setting.rb`, `app/models/fleet_event.rb` | Columns + validation |
| `app/controllers/api/v1/fleet_notification_settings_controller.rb` | Settings + status |
| `app/policies/fleet_event_policy.rb`, `fleet_discord_role_policy.rb` | Permissions |
| `app/frontend/frontend/pages/fleets/[slug]/settings/discord.vue` | Settings UI |
| `app/frontend/frontend/pages/fleets/[slug]/events/[event]/edit/signup.vue` | Event UI |

## Discovery Log

- **2026-12-16** Initial research and plan creation
- **2026-12-16** The event params filter ran without a fleet, so `accepted_fleet_membership` was nil and every ping param was dropped; the controller now passes `context: {fleet: @fleet}`.
- **2026-12-16** Ping fields follow a new `set_event_discord_pings` capability; `FleetDiscordRolePolicy#index?` takes the same list so whoever may aim a ping can load the roles.

## Progress
- [x] Phase 1
- [x] Phase 2
- [x] Phase 3
- [ ] Review
