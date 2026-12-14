# Taxi Leonida

![Taxi Leonida — a passenger steps out of an orange taxi](media/portwatch/banner.png)

A story-mode taxi career for GTA VI, built with [VISE](https://github.com/letilav0/VISE). Pick up NPC passengers, drive them to curbside stops, earn in-game cash, and unlock harder fares as you build a streak.

Project website: [www.v3ry3d.com](https://www.v3ry3d.com).

portwatch-verify-qfqzg5b4azvp

## Requirements

- GTA VI build **1.0.2.1**, story mode, on a Windows runner supported by VISE. Developed against a VODKA/LARP setup; other runners and builds have not been verified.
- [VISE v0.5.2](https://github.com/letilav0/VISE/releases/tag/v0.5.2) with the Luau plugin and both `_CREATE_PED` and `_ADD_CASH` available. Check `vise.log` if either bridge is missing. The game build number is not the VISE version.

## Install and play

1. Download `Taxi-Leonida-v1.0.0.zip` from the [release page](https://github.com/v3ry/taxi-leonida/releases/tag/v1.0.0).
2. With the game closed, copy `taxi-leonida-service.luau` into the VISE `scripts` directory, typically `vodka-win64/scripts/`. Remove any older copy of the service and the legacy `03-taxi-leonida.luau` if installed. Keep a separate save when trying mods.
3. In free roam, get into the driver's seat of an existing **Stanier G2** or **Sojourn** and press **T**. The default configuration accepts the civilian variants of those base models as well as taxis. Press **T** again to stop the service.
4. Follow the GPS to your pickup and stop for the passenger to board. At the destination, pull over on the marked side and stop until the passenger gets out. Successful fares pay GTA dollars and the next fare dispatches automatically.

The five tiers add longer routes, tighter timing and multi-stop fares. The service uses the game's standard waypoint and will not replace your own: clear a manual waypoint before starting. Drop-offs look for a usable roadside stop with pedestrian access; they do not target specific building entrances. The scripts included in this release display **French** in-game text.

## Experimental: TOTO spawner

The optional [`experimental/taxi-toto.luau`](experimental/taxi-toto.luau) is **not included in the installation ZIP**. It is not required for missions. To test it, add it beside the service script, then type **T O T O** quickly while on foot near a clear road. If prompted, enter the new Stanier and exit without moving it so the script can identify it before applying the Taxi 1 preset.

**Known issue:** On the tested runner the Taxi 1 preset has rendered the wheels, plate and roof sign without the body. The experimental version logs and attempts to restore the stock chassis slot if it changes, but this does not prove that the body will render. If it is invisible, remove the optional script and use an existing vehicle instead. For reports, include the `[taxi-toto] Châssis` lines from `vise.log` and the VISE and game versions. Do not upload full logs containing private information.

## Uninstall

Close the game and remove the Luau files you installed from `scripts/`. Removing them disables the mod; it does not reverse previously earned in-game cash or erase career data already written to your save.

## Development

With Python 3, Luau CLI 0.750 (`luau` and `luau-compile` on `PATH`) and a checkout of VISE at `v0.5.2`, run:

```sh
python tests/check.py /path/to/VISE
```

This runs VISE's strict validator, compiles both scripts and executes mock gameplay scenarios. It does not launch GTA VI or verify rendering or NPC behavior on a live runner.

## License

The mod's source code is licensed under the [MIT License](LICENSE).

Thanks to the [VISE project](https://github.com/letilav0/VISE) for the SDK and native documentation. This project is unofficial and includes no game files or VISE binaries.
