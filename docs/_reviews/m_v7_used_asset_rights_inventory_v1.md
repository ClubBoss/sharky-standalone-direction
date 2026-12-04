# M-V7.USED-ASSET-RIGHTS — inventory of the art the app actually uses (v1)

Status: working inventory, 2026-12-04. Collected from the repository at the
head of `origin/main` plus the Sharky Wave C branches; it records what the
repository can show, nothing more. It is not a rights decision.

## What this proves and what it does not

- Rights are **not confirmed for any file below.** The repository holds no
  licence, receipt, generation log or commercial-use record for any of them.
- Two kinds of provenance exist and neither is a rights record. (a) The
  owner's note: the original art is AI-originated (Atlas `ART-03.SOURCE`, `ART-01.RIGHTS`). An owner note records
  provenance; it does not establish rights. The Atlas itself says this is not
  confirmation of commercial rights and not an art GO.
  (b) Project lineage, for R58 only: it is the project line R35-B / R34 (Atlas handoff record; `805f3264f` "R62-D: polish r58_6max.png rail
  via Thin-Plate Spline R34 registration", 2026-11-30). That shows where the
  file came from in the project, not what tool made the source or that commercial
  use is cleared. Rows below say "project lineage" only where (b) exists.
- "Unknown" below means no record was found, not that the right is absent.
  Unknown rights are not counted as confirmed anywhere.
- First commit is the commit that added the file (`git log --diff-filter=A`),
  i.e. when it entered the repository, not when or how it was made.

## Table and room art (runtime)

| File | Used by | Size | sha256 (12) | Entered repo | Provenance record | Rights |
|---|---|---|---|---|---|---|
| `assets/design/sharky/master_table/r58_6max.png` | R58 master table (`act0_scene_profile_v1.dart`) | 965×1630, 1.6 MB | `4761dd684c63` | 2026-11-29 `bfcd9cc92` "Register approved R58 art" | project lineage R35-B/R34 (`805f3264f`, Atlas handoff); "approved" is a design approval; no rights record | unknown |
| `assets/design/sharky/pw_c3/owner_clean_table_candidate_965x1629.png` | prepared F7 scene profile (`act0_scene_profile_v1.dart`) | 965×1629, 2.7 MB | `a34b9cec6cdb` | 2026-11-04 `cbe07c5d9` | name says owner-supplied candidate; no record of origin | unknown |
| `assets/act0_render_class/hybrid_scene_shell_v4.png` | hybrid scene shell (`act0_scene_hybrid_shell_v1.dart`) | 941×1672, 3.2 MB | `866873ff099f` | 2026-09-12 `759b31896` "arbitrated V4 production plate" | none | unknown |
| `assets/act0_render_class/hero_pov_foreground_v3.png` | hybrid shell, Hero foreground | 2048×682, 0.7 MB | `9f9d4301c2f6` | 2026-09-11 `74c82376c` | none | unknown |
| `assets/act0_room/room_plate_v1.png` | room plate (`act0_scene_room_plate_v1.dart`, runner shell) | 1254×1254, 3.0 MB | `9fd5f3ca7886` | 2026-09-11 `7b480838e` | none | unknown |
| `assets/design/sharky/home/poker_lounge_reference_v2.png` | Academy leaf style (`academy_leaves/`) | 1254×1254, 1.6 MB | `7d97dd8e14df` | 2026-11-04 `4e98a1c01` | file name says "reference"; none | unknown |

## Mascot, worlds and icon

| File | Used by | Size | sha256 (12) | Entered repo | Provenance record | Rights |
|---|---|---|---|---|---|---|
| `assets/images/mascot/r59/sharky-{hint,miss,earned,self-repair}-{56,120}pt@3x.png` (8 files) | R59 Sharky states (hint, miss, earned, self-repair) | 168² and 360², 39–120 KB each | e.g. `695b2411d0` (hint 120), `326b7bcced` (miss 120), `6673dc2646` (earned 120), `12ccfcc3fb` (self-repair 120) | 2026-11-29 `9000ef8ec` "approved R59 identity" | none | unknown |
| `assets/images/mascot/sharky_neutral_fallback_v1.png` | neutral fallback (`act0_sharky_presence_v1.dart`, `act0_club_night_components_v1.dart`, skin tokens) | 1254², 0.7 MB | `d5b6a966f6c3` | 2026-07-13 `92958c127` "provisional Sharky neutral Alpha fallback" | commit message says provisional | unknown |
| `assets/design/sharky/worlds/world_01.png … world_12.png` | world emblems on Home and Learn (`act0_world_emblem_v1.dart`) | 168², 574 KB for the 12 | `4b3c1076c50e` (world_01) | 2026-12-03 `25ac24c24` (#1003) | none | unknown |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png` (and the generated set) | iOS app icon | 1024² | `5a74fbc30ddd` | last changed 2026-11-29 `9000ef8ec` | none | unknown |
| `assets/skin_v1/app_icon.png` | icon slot (`act0_skin_asset_slots_v1.dart`) | 1024², 0.4 MB | `0571db44ff50` | 2026-11-26 `8cb5c5929` (B116 drop-in slot) | `assets/skin_v1/README.md` asks for rights and provenance to be supplied with the art; none supplied | unknown |

## Findings that block a rights statement

1. **No licence, generation-log or rights file exists for any asset** (R58 has project lineage only, see above). The skin slot README
   (`assets/skin_v1/README.md`) already requires "rights and provenance … for
   owner approval"; no delivery has carried them.
2. **`assets/skin_v1` expression slots are empty.** Only `app_icon.png` is
   present; `sharky_neutral/happy/thinking/concerned.png` are declared but not
   delivered, so those slots fall back to the existing visuals.
3. **The app icon differs from the slot file.** The iOS 1024 icon (`5a74fbc30ddd`)
   is not the slot `app_icon.png` (`0571db44ff50`); the icon in the app was
   replaced on 2026-11-29, the slot file was not.
4. **Dangling legacy references.** `lib/theme/brand_assets.dart` names
   `assets/brand/mascot_shark.png` and `assets/brand/logo.png`; neither file is
   in `assets/brand/` (only `logo.svg`, `mascot.svg`, `icons/`). Not on the
   active learner path as far as the active-UI scope shows; not verified at
   runtime.
5. **Uncommitted B7 character art is out of this inventory.** `assets/act0_characters/`
   is untracked in the main checkout and not part of any branch here.

## What unblocks a rights statement

For each row: the generation tool and terms of use, the prompt or source
files, the date and the account that produced it, and an owner statement of
commercial-use rights. One owner-signed line per file (or per set) added next
to the asset, or in this table, turns "unknown" into "recorded". Until then
the release gate must treat every row as unconfirmed.
