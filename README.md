# Taxi Leonida v1.8.0 — Living Passengers

![Taxi Leonida — a passenger steps out of an orange taxi](https://raw.githubusercontent.com/v3ry/taxi-leonida/main/media/portwatch/banner.png)

A story-mode taxi career for GTA VI, built with [VISE](https://github.com/letilav0/VISE). Pick up NPC passengers, drive them to curbside stops, earn in-game cash, and unlock harder fares as you build a streak.

Project website: [www.v3ry3d.com](https://www.v3ry3d.com).

portwatch-verify-qfqzg5b4azvp

## Requirements

- GTA VI build **1.0.2.1**, story mode, on a Windows runner supported by VISE. Developed against a VODKA/LARP setup; other runners and builds have not been verified.
- [VISE v0.8.0](https://github.com/letilav0/VISE/releases/tag/v0.8.0) with the Luau plugin and both `_CREATE_PED` and `_ADD_CASH` available. Check `vise.log` if either bridge is missing. The game build number is not the VISE version.

## Install and play

1. Download and extract [Taxi-Leonida-v1.8.0.zip](https://github.com/v3ry/taxi-leonida/releases/download/v1.8.0/Taxi-Leonida-v1.8.0.zip). Back up your save before upgrading. Keep your customized `.data/taxi-leonida-service.json` if upgrading.
   For controller support, replace the extracted script with [taxi-leonida-service.luau from this branch](scripts/taxi-leonida-service.luau) before installing. The v1.8.0 ZIP predates these shortcuts.
2. With the game closed, copy `taxi-leonida-service.luau`, `.data/taxi-leonida-service.json` (preserve the `.data/` subfolder) and the `taxi_us/`, `taxi_living/` and `taxi_fonts/` folders into `vodka-win64/scripts/`. Replace the old service and remove any duplicate copies or legacy `03-taxi-leonida.luau`. Keep a separate save when trying mods. On upgrade, keep your existing JSON instead of overwriting it.
3. In free roam, get into the driver's seat of an existing **Stanier G2**, **Sojourn**, **Karin Allander**, **Karin Vivanite** or **Declasse Granger** (not the 3600LX) and use the [service shortcut](#controls). On DualShock 4 or DualSense, hold **L1** and tap **D-pad right**. On Xbox, use **LB + D-pad right**. On keyboard, press **T**. The default configuration accepts the civilian variants of those base models as well as taxis. Repeat the service shortcut to stop the service.
4. Follow the yellow marker to your pickup and stop for the passenger to board. At the destination, pull over on the marked side and stop until the passenger gets out. Successful fares pay GTA dollars and the next fare dispatches automatically.

The five tiers add longer routes, tighter timing and multi-stop fares. Drop-offs target nearby roadside stops, not building entrances.

## Controls

| Action | Keyboard | Xbox | PlayStation (DualShock 4 / DualSense) |
| --- | --- | --- | --- |
| Start or stop service, restart from report | T | LB + D-pad right | L1 + D-pad right |
| Enlarge HUD | Ctrl + ↑ | LB + D-pad up | L1 + D-pad up |
| Shrink HUD | Ctrl + ↓ | LB + D-pad down | L1 + D-pad down |
| Reset HUD to 100% | Ctrl + 0 | LB + D-pad left | L1 + D-pad left |

Hold the shoulder button shown above (L on Nintendo), then tap a direction on the D-pad. Both input methods stay active. When VISE detects a controller, prompts switch to gamepad. They then follow the last taxi shortcut used and return to keyboard on disconnect. Keyboard shortcuts take priority if both fire in the same frame. The script does not suppress the game's own controls.

**PlayStation on PC** — Use the directional buttons to the left of the touchpad. Keep L1 held and tap once per adjustment. The HUD shows `[L1+->]` for service. If a remapper presents the controller as Xbox, the HUD shows LB instead. The same physical shoulder button works with the default mapping.

## Living Passengers

- Meet talkative and quiet passengers. Returning voices recognize you during a shift and can add a $15 or $30 loyalty tip.
- Hear 120 new US English voice clips across 10 voices, including reactions to hard braking, crashes, detours and detected pedestrian impacts.
- Speed reminders are limited to **one per fare**, only after more than 144 km/h for six continuous seconds. Quiet passengers and rush fares skip them entirely.
- Change the radio or drive smoothly for 20 seconds to earn a $25 bonus. Listen for rush fares and mid-trip changes of destination.
- Some passengers try to leave without paying. The log distinguishes a fare evasion from a failed wallet credit. Easy mode and forced calm passengers disable fare evasion.

The new passenger labels are in French or English, with English fallback. The save format has not changed.

## Previous updates through v1.7.2

- **Wallet audit:** search `vise.log` for `[taxi] TX`. Each fare logs an ID, expected payout (tip included), balances before and after, the balance returned by VISE, the observed change and the difference (`gap = delta - expected`). IDs restart when the script reloads. Balance data stays in your local log; redact it before sharing.
- **Payment safeguards:** `OK` means the balances agree. `MISMATCH` means they disagree; `FAILED` means the credit call did not confirm success. Both stop service without recording a successful fare or retrying the payment. `UNVERIFIED` means VISE accepted the credit but a balance read was unavailable; the fare still counts. The audit does not check the native cash animation or recover earlier transactions.
- **Dispatch:** searches nearby eligible civilians while retrying rejected spawn requests. A search area points to a previous pickup, not a guaranteed passenger.
- **Navigation:** keeps the marker during curb adjustments when possible and requests a missing route again without replacing your personal waypoint. VIP trips can target distant locations before road data loads instead of defaulting to a short local hop.
- **Live HUD:** Use the [HUD shortcuts](#controls) to adjust the panel and supported fonts from 75% to 200% in steps of 25 percentage points or reset to 100%. Settings persist through VISE storage.
- **Vehicles:** adds Allander, Vivanite and Granger alongside Stanier G2 and Sojourn.

## Smart Dispatch & Navigation

- Get a pickup area and an estimated distance and fare for direct trips. Dispatch continues automatically after each fare.
- The planner considers 104 locations across six categories, weighted by in-game time. It avoids the last eight named destinations and falls back to road nodes when needed. Sampled road nodes help estimate detours, not exact driving distance.
- Both curbs are scored. Stop near a passenger on the same side and level for walk-up boarding from up to 20 m away. A HUD pulse signals proximity; passengers are asked to walk away after drop-off.
- **Experimental navigation:** yellow pickup and white destination markers replace personal waypoint edits. If a personal waypoint is active or its state is unknown, the taxi skips the route request. Follow the taxi marker, not your own GPS line.

**Validation:** Luau compilation, VISE checks and offline simulations. Marker rendering, route behavior and pedestrian movement have not been verified in game. If navigation is unstable, close the game and restore [v1.6.3](https://github.com/v3ry/taxi-leonida/releases/tag/v1.6.3).

Location data adapted from [VISE v0.5.2](https://github.com/letilav0/VISE/blob/v0.5.2/plugins/vise-menu/src/world_poi_catalog.hpp), credited there to [shyncf-source](https://github.com/shyncf-source/gta6-runtime-hashes). See `VISE-LICENSE.txt`.

## HUD size

With the game closed, edit `scripts/.data/taxi-leonida-service.json`. Keep your other settings. Add a comma after the previous field if needed. Example:

```json
{
  "difficulty": "normal",
  "custom_percent": 80,
  "force_calm_passengers": false,
  "hud_scale": 1.5
}
```

Use a number from 0.75 to 2.0. Missing or invalid settings preserve the default (1.0). Start with 1.25 or 1.5 for high DPI. The panel, timer and shift report fit the viewport, so smaller displays may cap the requested size. At non-default scales, Latin and Cyrillic text uses the included Noto Sans (SIL OFL, see `scripts/taxi_fonts/LICENSE.txt`). Chinese, Korean and Japanese retain the VISE font for glyph coverage, as does the fallback if custom fonts are unavailable; the panel and timer still scale. Restart and check `[taxi] HUD scale:` in `vise.log`.

New vehicle support is based on VISE base model IDs, not livery detection. Boarding, seat layouts and font rendering still require in-game confirmation.

## Driving difficulty

With the game closed, edit `scripts/.data/taxi-leonida-service.json`. Change `"difficulty": "normal"` to `"difficulty": "hard"` for 15% less driving time, for example. Open in Notepad and save as UTF-8, keeping the quotes and comma. Do not rename the service: VISE matches this JSON to its script name. The previous `lib/taxi_leonida_config.luau` is no longer read; copy any custom settings manually. Restart the game and look for `[taxi] Driving timer` in `vise.log`.

- `easy`: 120% of normal time
- `normal`: 100% (default, unchanged)
- `hard`: 85%
- `expert`: 70%
- `custom`: set `custom_percent` between 50 and 150 (80 means 20% less time).

Easy automatically calms passengers. Set `"force_calm_passengers": true` to apply this to every difficulty. False keeps the Easy-only behavior. Calming reduces ambient reactions, softens comfort penalties and allows one early reboarding attempt near pickup while stationary. Critical damage still ends the shift.

Difficulty changes the driving budget for each leg, including reroutes. Rush deadlines are derived from that budget. Pickup and boarding timers, fare rates and career tiers are unchanged. Missing or invalid settings fall back to normal. Keep your customized file on future upgrades.

## v1.6.3 — Calmer Passengers

- Easy now reduces passenger reactions during pickup and boarding, including the second passenger. Hard braking costs one comfort point, non-critical damage penalties are halved, and the initial braking grace period is eight seconds.
- If the passenger steps out just after boarding, the driver gets one chance to pick them up again near the original stop. Stay stationary. Critical damage still ends the shift.
- Set `"force_calm_passengers": true` in `scripts/.data/taxi-leonida-service.json` for calmer passengers on any difficulty. Missing or false means Easy only. The default difficulty remains Normal.

**Upgrade:** Close the game, back up your save, extract the installation ZIP into `vodka-win64` and keep your customized JSON. Existing career data is compatible. Only one taxi service script should be active.

## v1.6.2 — Roadside Pickup & Longer Fares

- Look for a sidewalk first, then a road edge, then an estimated shoulder if edge data is missing. Occupied pickup sites trigger another search instead of ending the shift. Estimated shoulders may still have obstacles.
- Plan longer rides using road nodes, then refine the stop within 210 m. Four distance targets per tier, with VIP targets up to 5.5 km. Friend pickups still require a real passenger.
- Cornering no longer counts as braking. Hard braking affects comfort and tips but cannot cancel a ride by itself. Brief mission flags suspend the fare before a confirmed mission ends the shift.
- In v1.6.2 and v1.6.3, players had to clear their personal waypoint first. This no longer applies in v1.7.0.
- Normal career, progression and in-game payouts enabled by default. Optional secondary profile and temporary test mode. Existing career key and save format retained.

### Optional profiles (edit only with the game closed)

Keep `CAREER_PROFILE="default"`, `TEST_MODE=false`, `TEST_RANK=0` and `RESET_CAREER=false` for the standard career. `"secondary"` uses separate stats but the same GTA wallet. `TEST_MODE=true` keeps progress in memory without paying the wallet or saving taxi stats; `TEST_RANK=1` through `5` forces a tier for testing. To intentionally reset a normal profile, back up the story save, set `RESET_CAREER=true` and use the [service shortcut](#controls) twice within four seconds. On PlayStation, hold L1 and tap D-pad right once to open the prompt and again to confirm. Restore `false` afterward. `RESET_ID` is single-use per profile and story save.

## v1.6.1 — Language detection fix

Automatic detection now accepts hashed language codes and legacy IDs. This fixes the English fallback observed with French subtitles. Upgrade the script and install the new `taxi_living/` folder alongside `taxi_us/`.

## v1.6.0 — The Career Update

**Back up your GTA save before playing.** This build migrates the four-field v1.5.0 record in place on the first successful stats write. It keeps completed fares, active streak, total earnings and best payout. We credit 100 XP per earlier fare (up to 100,000), one passenger per fare and the current streak as the initial record. Earlier mileage, reviews, tips, failures and perfect rides were not tracked. They start at zero. The old script cannot read the new C2 record: restore the backup before rolling back. VISE stages the record; save the game normally after a shift. If the HUD says Not saved, end the shift with the [service shortcut](#controls) to retry the stats write. Never repeat a cash payment manually.

Use the [service shortcut](#controls) to start and end a shift. The 14-second report compares shift totals with lifetime stats. Repeat the shortcut during the report to start another shift immediately. The top tier indicator (1–5) is job difficulty, not your career level (1–50). The gold bar below comfort tracks level progress. Your profile follows the active save, not a particular vehicle.

### Passenger goals

A shuffled set of ten passenger types gives each fare a secondary objective. The displayed bonus is included in the tip when earned, not added twice. Missing it does not cancel the ride. Time goals count actual driving-phase time against the combined driving budget, not boarding or routing. Parking goals use the final curb only. Damage and sudden movements are inferred from body health and changes in velocity. Voice profiles now include quiet riders and talkative regulars.

- Local: at least 88% comfort (+$12); starts chatting sooner.
- Executive: use at most 65% of the available time (+$32).
- Senior: keep 97% comfort and avoid abrupt driving (+$35).
- Collector: no detected body damage (+$24); damage costs more comfort.
- Photographer: finish within 2 m of the curb marker (+$28).
- Critic: finish with 100% comfort (+$39); no small talk.
- Student: use at most 85% of the available time (+$18).
- Surgeon: finish within 75% of the time without damage (+$42).
- Musician: avoid sudden changes of velocity (+$26). Like seniors, musicians are more sensitive to jolts.
- Celebrity: keep 95% comfort and finish within 3 m (+$50); no small talk.

### Meter, stars and XP

The live dollar amount is an estimate including tip and applicable scenario bonuses. Only a confirmed exit pays. The running distance is measured with the rider aboard. Meter credit increases by $1 per 24 billable metres. To reduce loop farming, each leg unlocks up to 1.55 times its best progress toward the curb plus 20 m, never more than sampled travel. Stationary drift and implausible jumps are filtered. Actual roads can be longer. The multiplier applies to the base and metered fare, not tips or scenario bonuses: **3rd / 5th / 10th / 15th / 20th** consecutive successful fare earns **1.2x / 1.5x / 2x / 2.5x / 3x** respectively. Driver failures break the streak; technical retries do not.

Stars average actual reviews (shown as --/5 until the first). Lose one star per ten comfort points lost and one for missing the goal, down to one. A driver failure during the ride counts as two stars. Maintain at least 4.8 after five reviews to earn $10 extra tip. Perfect rides require full comfort, a met goal, no damage and no harsh manoeuvres. XP rewards difficulty, billable distance, goals, perfect rides and scenario bonuses. Each fifth career level adds $2 to the base rate, up to $20 at level 50. Mileage and earnings in the report count paid rides only. Shift duration uses active game time.

Offline validation covers simulated payments, save migration, recovery, level thresholds, passenger objectives and HUD calls. Live game rendering, save persistence after restarting GTA and driving sensitivity still need testing on your runner.

## Route variety and passenger stability

If a passenger model fails to load, the service retries streaming and tries alternate models at the same curb. If this persists, report the `[taxi] template` lines from `vise.log` and your VISE version.

The script plans the route while the passenger boards. The destination and timer wait for boarding confirmation.

- Routes start near the current taxi position. Each tier rotates between four distance targets, with longer VIP trips targeting up to 5.5 km. The planner varies direction and avoids the last six destinations during its initial search.
- Longer legs get extra time. Distances are straight-line targets, not guaranteed road mileage. Main legs retain at least 75% of the requested distance and tier floors of 300 / 550 / 900 / 1,200 / 1,800 m. A suitable road is still required.
- Boarding now checks both the seat and vehicle. Brief detection gaps no longer immediately cancel a fare. The driver can wait for one automatic reboarding attempt near pickup, and technical passenger loss preserves the streak.

Tested with simulated routes, seat changes and passenger loss. Full-map coverage and live behavior on long trips remain unverified.

## Pickup and boarding stability

- Search up to six pickup locations per attempt before redispatching when no pickup site is free. Retry a busy spawn queue without duplicating accepted requests.
- Recognize passengers who use a different seat. If boarding stalls while parked, retry once, preferring another free seat. A technical boarding timeout no longer resets the streak.
- Allow brief movement during boarding and two extra seconds to finish a stop when already stationary within five metres of the destination.
- Log the failed phase and pickup conditions for troubleshooting.

## Special fares

Friend pickups are the only fares with an intermediate stop. They first appear after nine completed fares. Other fares go directly to the destination. All bonuses are included in the final payment.

- Friend: the original rider stays seated while a second NPC boards (+$50). Wait for both to exit at the destination. If the second passenger cannot be staged, the route switches to a direct fare without the bonus.
- Address change: during the ride, if a suitable road is available, a new road target can replace the original destination (+$35). The timer is recalculated.
- Rush: beat the shorter bonus clock for $65 extra. Missing it leaves the normal fare deadline intact.

**Empty wallet fix:** you can start with $0. The script attempts a single credit after drop-off. Successful payments were logged in game; the special fares were tested with mocks, not all in live gameplay. If your game language is misdetected, set `LANGUAGE_OVERRIDE` to `"fr"` for French.

## Game-time countdowns

Timers, fare logic and HUD messages stop when the game clock freezes. If the game clock is unavailable, the script logs a warning and falls back to host time. Audio already playing may finish. Tested with simulated pauses, reboarding and payments, not a full in-game run.

## Live taxi HUD

The top-right panel shows how much time you have left, the distance to the marker, your next task, passenger comfort and your streak. The countdown turns amber at 20 seconds and red at 10. Multi-stop fares show the current leg. When the panel is unavailable the service falls back to the objective display.

![Earlier v1.5.0 HUD showing 01:02 left and 255 m to the passenger](https://raw.githubusercontent.com/v3ry/taxi-leonida/v1.5.0/media/portwatch/gallery-hud.jpg)

## US voice pack

Ten synthetic American passenger voices and two radio dispatchers deliver 244 voice clips. The dispatcher calls when the pickup is confirmed. A rider keeps the same voice from boarding to drop-off. Longer trips can trigger small talk, a request to hurry, or a reaction to rough driving. Multi-stop fares have an extra cue.

Set `VOICE_VOLUME` at the top of the script from `0` (mute) to `1` (full volume), or set `DISPATCH_RADIO=false` for passengers only. No extra key or online service is required. The clips play through VISE's `audio.play_at` on Windows, centered, without replacing game dialogue or animating lips. Original game speech can still be heard. If audio isn't available, missions continue silently. Check that `scripts/taxi_us/ava_arrival1.opus` exists and, on Windows N, install the Media Feature Pack if needed.

See the [original dialogue](voices.tsv) and [Living Passengers dialogue](living.tsv) for voice names and lines. Speech was synthesized with Microsoft English (US) voices via edge-tts and encoded as mono Ogg Opus. These are not recordings from the game. Playback and mixing have not been tested in a live game.

## In-game languages

The service tries to follow the current game text language. Supported translations: English, French, German, Italian, Spanish (Spain), Spanish (Mexico), Brazilian Portuguese, Polish, Russian, Japanese, Korean, Simplified Chinese and Traditional Chinese. No network access is required in-game. Prompts are translated, not voices. Some diagnostic log messages remain in French.

If the runner doesn't expose the language or returns an unknown ID, the service uses English. If your runner reports the wrong language, change `LANGUAGE_OVERRIDE` at the top of `taxi-leonida-service.luau` from `"auto"` to `"en"`, `"fr"`, `"de"`, `"it"`, `"es-ES"`, `"es-MX"`, `"pt-BR"`, `"pl"`, `"ru"`, `"ja"`, `"ko"`, `"zh-CN"` or `"zh-TW"`, then reload. Check the `Language:` line in `vise.log`. Language detection, formatting and fallback were tested with mocks; actual runner IDs and font rendering still need a live check.

## Experimental: TOTO spawner

The optional [stock-only TOTO script](https://github.com/v3ry/taxi-leonida/blob/v1.8.0/experimental/taxi-toto.luau) is **not included in the installation ZIP**. Remove older TOTO versions: a crash was reported after exiting the vehicle with the old customization logic. The replacement requests a civilian Stanier G2 without changing any parts. This optional spawn shortcut requires a keyboard. For controller-only play, use an existing eligible vehicle. To try it, add the script beside the service and type **T O T O** quickly on foot near a clear road. If it doesn't appear, use an existing vehicle. No need to get out and back in.

## Uninstall

Close the game and remove `scripts/taxi_us/`, `scripts/taxi_living/`, `scripts/taxi_fonts/` and the Luau files you installed. Removing them disables the mod; it does not reverse previously earned in-game cash or erase career data already written to your save.

## Development

With Python 3, Luau CLI 0.750 (`luau` and `luau-compile` on `PATH`) and a checkout of VISE at `v0.8.0`, run:

```sh
python tests/check.py /path/to/VISE
```

This runs VISE's strict validator, compiles both scripts and executes mock gameplay scenarios. It does not launch GTA VI or verify rendering or NPC behavior on a live runner.

## License

The mod's source code is licensed under the [MIT License](LICENSE).

Thanks to the [VISE project](https://github.com/letilav0/VISE) for the SDK and native documentation. This project is unofficial and includes no game files or VISE binaries.