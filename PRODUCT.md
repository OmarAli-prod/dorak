# Product

<!-- impeccable:product-schema 1 -->

## Platform

android

## Users

Gym members at any gym that installs Dorak QR stickers on its machines. They use the app on the gym floor: phone in one hand, often between sets, sweaty, glancing for a few seconds at a time, under mixed gym lighting. Their job is to know whether a machine is free, how long the wait is, and to claim a place in line without standing next to the machine.

## Product Purpose

Dorak (Arabic "دورك", "your turn") is a live, shared queue for gym machines. Members see every machine's status and estimated wait, scan a machine's QR sticker to open it, join or leave its queue, start when it is free, and mark themselves done. Success means fewer people hovering around equipment and no arguments over who is next.

## Positioning

The queue lives on the machine: a physical QR sticker on each machine resolves to its live line, so joining takes one scan instead of asking around. The wait shown is computed from real queue state (turn length times people ahead), not a guess.

## Operating Context

- Members open the app either from the machine list or by scanning a sticker encoded `dorak:machine:<CODE>`; the code (e.g. `DRK-05`) is also printed under the sticker for manual entry.
- Queue state syncs live across phones through Firestore; several members watch the same machine at once.
- Identity is a temporary on-device member ID plus a display name (1–40 characters) shown in queues. Sign-in is anonymous; real accounts are a later phase.
- Intended to serve many gyms; the product must stay gym-neutral, not tied to one campus.

## Capabilities and Constraints

- Screens: Machines (list, status counts, filters by muscle group and favourites), Scan (camera + manual code), Machine detail (now, wait, queue, join/start/leave/done), Settings (theme, notification toggles, favourites), Profile (display name, member ID).
- Machine status is derived: free (no occupant), busy (occupant, empty line), queued (occupant plus people waiting).
- Wait estimate uses full turns; elapsed time of the current turn is not included.
- Flutter, Material 3, Provider, Firestore, mobile_scanner. Android first; phones primary, tablets get a navigation rail at ≥700 dp.
- Notification toggles exist in Settings but no notification delivery is implemented yet. Favourites in Settings currently list mock machines, not live ones.

## Brand Commitments

- Name: Dorak (دورك).
- Signature green `#7CB701` stays the anchor. Neutrals, type, surfaces, and status colors may evolve.

## Evidence on Hand

- Seed machine data in `lib/data/machine_seeds.dart` (dev seeding only; the app reads the catalog from Firestore).
- No real gym photography, logos of partner gyms, user counts, or testimonials exist. Do not invent them.

## Product Principles

1. Glanceable first: status and wait readable in one look at arm's length.
2. One thumb, one tap: the primary action on every screen sits in thumb reach and names exactly what will happen.
3. Never leave the member guessing: every lookup, write, and camera state shows loading, success, or a specific recoverable error.
4. Fair and visible: queue order and position are always explicit.
5. Gym-neutral: nothing that ties the product to a single venue.

## Accessibility & Inclusion

Large touch targets (≥48 dp) for sweaty, moving hands; status never conveyed by color alone; text scales with system font size; legible in both light and dark gym lighting.
