# ThreeAges — สามวัยพิชิตอสูร
PC MMORPG prototype. Phase 1 level 1–100, planned cap 1000.

## Current status
Temporary child-scale procedural character, walk/run/jump/orbit camera and a first cell-streaming implementation. No final character art. Without extracted map, the main scene explicitly shows a movement-only test floor. Real map integration requires every 7z volume and actual Godot import/play verification. Fountain effects, distant skyline, collision optimization, spawn calibration and final rendering remain unverified or pending.

## Local test
Godot 4.5.2 recommended. To prepare real map run `python tools/prepare_map.py` with 7-Zip CLI installed; open project.godot and wait for import. F5 plays. WASD, Shift, Space, mouse, wheel; Esc releases mouse, right click captures it. Desktop renderer targets Forward+. Actual map import and GPU performance must be verified.

## Windows build
Use matching Godot export templates. After preparing assets and importing, export Windows Desktop preset. Do not treat movement-only preview as map acceptance.
