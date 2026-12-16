# Chrome preview (private)
This is a reduced central-city test, not the full PC game. Uses Godot Web Compatibility, 512px textures, a subset of chunks within 165m of the origin, and a 120m return-to-spawn boundary. The PC build remains Forward+ with full assets. Browser still downloads and caches a game pack.
1. Check the Chrome city preview workflow succeeds.
2. Open this repository in GitHub Codespaces. Port 8000 is configured for forwarding.
3. If it does not automatically start, run `bash browser/start.sh` in the terminal.
4. In Ports, keep 8000 Private and open its browser URL.
To load a newer build, stop the existing server, pull latest changes, and run the same command again. The script downloads the newest successful Chrome artifact to the Codespace, not to the user's PC. If GitHub CLI lacks Actions read authorization, sign in with an account that has repo access. Codespaces may count against the account's quota. No public deployment.
