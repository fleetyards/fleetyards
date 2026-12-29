# Security Policy

## Reporting a vulnerability

Please don't open a public issue or post about it on Discord.

Report it privately through
[GitHub's vulnerability form](https://github.com/fleetyards/fleetyards/security/advisories/new).
If you can't use GitHub, write to info@fleetyards.net.

Tell me what is affected, how to reproduce it, and what an attacker could do with it.

## What to expect

Fleetyards is a one-person project. I aim to answer within a week and will keep you
posted until the issue is fixed. Please give me the chance to ship a fix before you
publish anything. I'm happy to credit you in the advisory. There is no bug bounty.

## Supported versions

Fixes go to [fleetyards.net](https://fleetyards.net) and the latest release. Older releases get no backports.

## Scope

In scope:

- The website, the API and the live updates on fleetyards.net
- Login, two-factor authentication and the OAuth provider
- Access to private hangar, fleet or account data

Out of scope:

- The browser extension and the overlay: report those in
  [sync](https://github.com/fleetyards/sync/security/policy) and
  [fy-overlay](https://github.com/fleetyards/fy-overlay/security/policy)
- Star Citizen, robertsspaceindustries.com and other third-party services
- Denial of service, load testing, spam and social engineering
- Scanner output and missing best practices without a demonstrated impact

## Testing

Only use accounts and data that belong to you. If you come across someone else's data,
stop there, don't keep a copy, and include it in your report.
