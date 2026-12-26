# Steam co-op

Follow [Play together](../README.md#play-together) to start a room. The project uses **480**, Steam's shared development App ID, in `wiener-wizard-3d/project.godot`. Use a fresh room password that you only share with teammates. A join code identifies a server and is visible to friends through rich presence while seats are open.

## How a room works

The flow follows Boxel's `crates/app/boxel-steam`. A signed-in Steam client handles rich presence, overlay invitations and outbound joins. Hosting also starts an anonymous Steam game server. Its public Steam ID becomes a 13-digit Crockford Base32 code grouped as `XXXX-XXXX-XXXXX`. Input accepts lowercase, spaces and common substitutions for zero and one. Steam Networking Sockets routes direct or relayed traffic on virtual port 28462. No separate code directory is needed.

Wiener Wizard runs the server in the host game process. The room is a party that lasts for any number of runs. Closing the host disconnects it. A fresh host session gets a fresh server identity. Boxel's persistent world process and game protocol are separate.

- `src/bridge.rs` binds Steamworks to Godot, polls callbacks and sockets, limits the host to three guest connections and publishes `+connect <code>`. Passwords stay out of invites and presence.
- `net/join_code.gd` handles the code and launch arguments. `net/steam_room.gd` handles sign-in, invitations and room transitions. An invite received during a run leaves that run intact.
- `net/steam_peer.gd` implements Godot's MultiplayerPeerExtension. A versioned handshake assigns a peer ID and checks the optional password before admitting the player to gameplay RPCs. The same host simulation, prediction and snapshots run on Steam and ENet.
- A room password is passed to the host through Steam's connection. It is temporary and intended for private playtests. There is no separate game ownership check or account system.

## Build from the repository root

Install Rust via rustup and the native linker for your platform. The toolchain and Cargo dependencies are pinned in this directory. The first build needs network access. The build script stages the extension descriptor, bridge and Steam API runtime in the ignored `wiener-wizard-3d/net/native/` directory. Restart Godot after replacing a loaded library.

```sh
python3 tools/build_steam.py
python3 tools/ww.py check --network
```

The check imports the project, verifies normal builds exclude the anonymous test client and runs an in-memory four-player Steam session plus a four-process LAN test. Check for `PASS native Steam extension loaded` in the generated `tests-steam.txt`. Without the native files the offline tests still run. CI also requires the native class to load on each desktop OS.

By default the build script targets the current machine. For universal Mac builds install both Rust targets and run the following on macOS.

```sh
rustup target add --toolchain 1.98 aarch64-apple-darwin x86_64-apple-darwin
python3 tools/build_steam.py --target aarch64-apple-darwin --target x86_64-apple-darwin
```

Export with the matching Godot preset after import. For Windows and Linux use an x86-64 toolchain. Include both dynamic libraries next to the executable or in the Mac app's Frameworks folder.

## Optional live relay test

This test contacts Steam on App ID 480. It needs Valve's game server runtime available to the loader. On the development Mac, set `WW_STEAMCMD_RUNTIME` to the directory containing the SteamCMD runtime libraries. No Steam account credentials are used. Run on a development checkout, with Godot closed.

```sh
python3 tools/build_steam.py --relay-test
# Use the Godot 4.8 executable on PATH or its full path.
godot --headless --path wiener-wizard-3d --import
WW_STEAMCMD_RUNTIME="$PWD/.tools/valve/runtime" python3 tools/relay_test.py
# Restore the normal extension even if the test failed.
python3 tools/build_steam.py
python3 tools/ww.py check --network
```

The test starts four Godot processes using anonymous server identities. It disables direct ICE on the connecting side, shares the code via a temporary file, enters a password, waits for four seats, then drives gameplay with bots. Each process must see four players, move, gain levels and record kills. Guests must also receive snapshots. The runner prints its log directory. Rebuild any other target architectures needed for export after this test.

## Before shipping

Set the game's assigned Steam App ID and configure its actual Steam launch target. Leave the anonymous relay harness on 480. With separate signed-in accounts, test code entry, overlay invites, friend joins from the menu and cold launch, wrong passwords, full rooms, late joining, loss of connection and a second run. Verify on separate networks, Windows and Steam Deck. The shared test App ID cannot uniquely launch Wiener Wizard from a closed game.
