# Taxi Leonida

![Taxi Leonida — a passenger steps out of an orange taxi](https://raw.githubusercontent.com/v3ry/taxi-leonida/main/media/portwatch/banner.png)

A story-mode taxi career for GTA VI, built with [VISE](https://github.com/letilav0/VISE). Pick up NPC passengers, drive them to curbside stops, earn in-game cash, and unlock harder fares as you build a streak.

Project website: [www.v3ry3d.com](https://www.v3ry3d.com).

portwatch-verify-qfqzg5b4azvp

## Requirements

- GTA VI build **1.0.2.1**, story mode, on a Windows runner supported by VISE. Developed against a VODKA/LARP setup; other runners and builds have not been verified.
- [VISE v0.5.2](https://github.com/letilav0/VISE/releases/tag/v0.5.2) with the Luau plugin and both `_CREATE_PED` and `_ADD_CASH` available. Check `vise.log` if either bridge is missing. The game build number is not the VISE version.

## Install and play

1. Download and extract [Taxi-Leonida-v1.5.0.zip](https://github.com/v3ry/taxi-leonida/releases/download/v1.5.0/Taxi-Leonida-v1.5.0.zip).
2. With the game closed, copy **both** `taxi-leonida-service.luau` and the entire `taxi_us/` folder into `vodka-win64/scripts/`. Replace the old service and remove any duplicate copies or legacy `03-taxi-leonida.luau`. Keep a separate save when trying mods.
3. In free roam, get into the driver's seat of an existing **Stanier G2** or **Sojourn** and press **T**. The default configuration accepts the civilian variants of those base models as well as taxis. Press **T** again to stop the service.
4. Follow the GPS to your pickup and stop for the passenger to board. At the destination, pull over on the marked side and stop until the passenger gets out. Successful fares pay GTA dollars and the next fare dispatches automatically.

The five tiers add longer routes, tighter timing and multi-stop fares. The service uses the game's standard waypoint and will not replace your own: clear a manual waypoint before starting. Drop-offs look for a usable roadside stop with pedestrian access; they do not target specific building entrances.

## Route variety and passenger stability

- Routes start near the current taxi position. Each tier rotates between four distance targets, with longer VIP trips targeting up to 5.5 km. The planner varies direction and avoids the last six destinations during its initial search.
- Longer legs get extra time. Distances are straight-line targets, not guaranteed road mileage. If distant roads or pedestrian access are unavailable, the search falls back to closer stops.
- Boarding now checks both the seat and vehicle. Brief detection gaps no longer immediately cancel a fare. The driver can wait for one automatic reboarding attempt near pickup, and technical passenger loss preserves the streak.

Tested with simulated routes, seat changes and passenger loss. Full-map coverage and live behavior on long trips remain unverified.

## Pickup and boarding stability

- Search up to six pickup locations per attempt before counting a technical failure. Retry a busy spawn queue without duplicating accepted requests.
- Recognize passengers who use a different seat. If boarding stalls while parked, retry once, preferring another free seat. A technical boarding timeout no longer resets the streak.
- Allow brief movement during boarding and two extra seconds to finish a stop when already stationary within five metres of the destination.
- Log the failed phase and pickup conditions for troubleshooting.

## Special fares

The five scenarios rotate automatically from Multi-stop onward, starting with a friend pickup at 9 and 14 completed fares. Earlier tiers introduce rush and rerouting. Press T only to start or end the shift. All bonuses are part of the final tip, never separate cash payments.

- Friend: board a second NPC in a separate seat (+$50). Wait for both to get out. If staging the friend fails the job becomes a grocery pickup.
- Grocery pickup: park for 16 seconds while the rider gets out for a curbside order (+$45). Order preparation is simulated on the HUD, not a shop interior or inventory transaction.
- Address change: inside 125 m of the last stop, a new viable curb can replace the original destination (+$35). The timer is recalculated.
- Rush: beat the shorter bonus clock for $65 extra. Missing it leaves the normal fare deadline intact.
- Round trip: wait 12 seconds at $4 per stationary second (up to $48), then drive back to a curb near the original pickup.

**Empty wallet fix:** you can start with $0. The script attempts a single credit after drop-off. Successful payments were logged in game; the special fares were tested with mocks, not all in live gameplay. If your game language is misdetected, set `LANGUAGE_OVERRIDE` to `"fr"` for French.

## Passenger stops and game-time countdowns

On Multi-stop and VIP fares, the rider gets out for a private call (9 seconds) or an address check (6 seconds). Stay parked until the rider is back in the taxi. Waiting earns an extra $25 or $40 respectively by tier, included in the final tip. The HUD describes the errand; no phone animation is simulated.

Timers, fare logic and HUD messages stop when the game clock freezes. If the game clock is unavailable, the script logs a warning and falls back to host time. Audio already playing may finish. Tested with simulated pauses, reboarding and payments, not a full in-game run.

## Live taxi HUD

The top-right panel shows how much time you have left, the distance to the marker, your next task, passenger comfort and your streak. The countdown turns amber at 20 seconds and red at 10. Multi-stop fares show the current leg. When the panel is unavailable the service falls back to the objective display.

![Night pickup with the new taxi HUD showing 01:02 left and 255 m to the passenger](https://raw.githubusercontent.com/v3ry/taxi-leonida/v1.5.0/media/portwatch/gallery-hud.jpg)

## US voice pack

Ten synthetic American passenger voices and two radio dispatchers deliver 124 original lines. The dispatcher calls when the pickup is confirmed. A rider keeps the same voice from boarding to drop-off. Longer trips can trigger small talk, a request to hurry, or a reaction to rough driving. Multi-stop fares have an extra cue.

Set `VOICE_VOLUME` at the top of the script from `0` (mute) to `1` (full volume), or set `DISPATCH_RADIO=false` for passengers only. No extra key or online service is required. The clips play through VISE's `audio.play_at` on Windows, centered, without replacing game dialogue or animating lips. Original game speech can still be heard. If audio isn't available, missions continue silently. Check that `scripts/taxi_us/ava_arrival1.opus` exists and, on Windows N, install the Media Feature Pack if needed.

The [dialogue list](voices.tsv) includes the US voice names. Speech was synthesized with Microsoft English (US) voices via edge-tts and encoded as mono Ogg Opus. These are not recordings from the game. Playback and mixing have not been tested in a live game.

## In-game languages

The service tries to follow the current game text language. Supported translations: English, French, German, Italian, Spanish (Spain), Spanish (Mexico), Brazilian Portuguese, Polish, Russian, Japanese, Korean, Simplified Chinese and Traditional Chinese. No network access is required in-game. Prompts are translated, not voices. Some diagnostic log messages remain in French.

If the runner doesn't expose the language or returns an unknown ID, the service uses English. If your runner reports the wrong language, change `LANGUAGE_OVERRIDE` at the top of `taxi-leonida-service.luau` from `"auto"` to `"en"`, `"fr"`, `"de"`, `"it"`, `"es-ES"`, `"es-MX"`, `"pt-BR"`, `"pl"`, `"ru"`, `"ja"`, `"ko"`, `"zh-CN"` or `"zh-TW"`, then reload. Check the `Language:` line in `vise.log`. Language detection, formatting and fallback were tested with mocks; actual runner IDs and font rendering still need a live check.

## Experimental: TOTO spawner

The optional [stock-only TOTO script](https://github.com/v3ry/taxi-leonida/blob/v1.5.0/experimental/taxi-toto.luau) is **not included in the installation ZIP**. Remove older TOTO versions: a crash was reported after exiting the vehicle with the old customization logic. The replacement requests a civilian Stanier G2 without changing any parts. To try it, add the script beside the service and type **T O T O** quickly on foot near a clear road. If it doesn't appear, use an existing vehicle. No need to get out and back in.

## Uninstall

Close the game and remove `scripts/taxi_us/` and the Luau files you installed. Removing them disables the mod; it does not reverse previously earned in-game cash or erase career data already written to your save.

## Development

With Python 3, Luau CLI 0.750 (`luau` and `luau-compile` on `PATH`) and a checkout of VISE at `v0.5.2`, run:

```sh
python tests/check.py /path/to/VISE
```

This runs VISE's strict validator, compiles both scripts and executes mock gameplay scenarios. It does not launch GTA VI or verify rendering or NPC behavior on a live runner.

## License

The mod's source code is licensed under the [MIT License](LICENSE).

Thanks to the [VISE project](https://github.com/letilav0/VISE) for the SDK and native documentation. This project is unofficial and includes no game files or VISE binaries.