# Deploying Briscola to Steam

1. Build the Steam staging folder using PowerShell from the project root:
   ```powershell
   ./build.ps1 -Target Steam
   ```
   This runs headless tests, exports the Windows 64-bit binary (`briscola.exe`) into `release/steam-depot/`, and copies `app_build.vdf` and `depot_build.vdf` into `release/steam-vdf/`.

2. Edit `release/steam-vdf/app_build.vdf` and `release/steam-vdf/depot_build.vdf`:
   - Replace `000000` with your Steamworks AppID.
   - Replace `000001` with your Steamworks Windows DepotID.

3. (Optional) Steamworks SDK / GodotSteam:
   - `src/autoload/steam_bridge.gd` automatically detects the `Steam` GDExtension singleton (GodotSteam) if present, initializes Steamworks, pumps callbacks, and sets Rich Presence.
   - If you add GodotSteam later, include `steam_api64.dll` in `release/steam-depot/`.
   - Even without GodotSteam, Steam's DRM-free wrapper or Steam Input works directly with the exported `briscola.exe`.

4. Upload via SteamCMD:
   ```powershell
   steamcmd +login <steam_user> +run_app_build "f:\Projects\briscola-godot\release\steam-vdf\app_build.vdf" +quit
   ```
