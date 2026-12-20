# Psi-Ops with DLSS 5 neural rendering

This is an unofficial setup guide and a small fix pack for **Psi-Ops: The Mindgate Conspiracy** (PC, 2005). They run the game through NVIDIA's DLSS 5 neural rendering, using [DLSS5-Feeder](https://github.com/jlrouzies-fr/DLSS5-Feeder).

**Page:** https://plicerin.github.io/Psi-Ops-DLSS5/

## What this is

Psi-Ops is a 32-bit Direct3D 9 game. DLSS5-Feeder bridges it to DLSS 5:
- dgVoodoo2 moves the game onto Direct3D 11.
- A ReShade add-on hands each frame to a 64-bit helper (`host64\`).
- The helper runs NVIDIA's neural-rendering model through the OptiScaler DLSS-NR fork.

The official DLSS5-Feeder installer sets all of that up. Psi-Ops then needs two more settings, which the fix pack applies:

| File | Setting | Why |
| --- | --- | --- |
| `dgVoodoo.conf` | `[General] FullScreenMode = false` | Exclusive fullscreen hid the game behind the helper and dropped it to about 22 fps. Windowed mode fixed both. |
| `dlss5-feed.cfg` | `host_window=3` | dgVoodoo reports a fullscreen swapchain even when windowed. This makes the helper start its window anyway ([DLSS5-Feeder #118](https://github.com/jlrouzies-fr/DLSS5-Feeder/issues/118)). |

The fix pack backs up each file before changing it, downloads nothing, and never touches `PsiOps.exe`. It also reports whether the NVIDIA runtimes in `host64\` carry a valid NVIDIA signature.

## Tested configuration

| | |
| --- | --- |
| Game | PC retail `PsiOps.exe`, SHA-256 `370c0f5963cec66c2f9d52d63a4a1a3519e9baeaa109bb6d75f94a79f0668818`. The test PC's copy also had a 120 Hz patch, which only takes effect with `VerticalSync=0` and was inactive during testing (`VerticalSync=1`). The fresh-install test used the unpatched exe. |
| GPU / driver | GeForce RTX 5070, driver 621.47 |
| Display | 3440×1440, windowed |
| Components | dgVoodoo2 2.87.5, ReShade 6.8.0 (add-on build), DLSS5-Feeder 2.0.0, OptiScaler-NR 0.8.93, NVIDIA `nvngx_dlssnr.dll` and `nvngx_dlss.dll` 310.9.16 (NVIDIA-signed) |
| Result | DLSS 5 GPU cost about 20 ms per frame (model about 14 ms, DLSS about 6 ms). 25–40 fps average in play, brief drops into the teens in heavy combat |

Other GPUs, drivers and runtime builds are untested.

## Install

1. **Optional:** install ThirteenAG's [Psi-Ops Widescreen Fix](https://github.com/ThirteenAG/WidescreenFixesPack/releases/tag/psiops). The tested setup used `ResX = 0`, `ResY = 0` (desktop resolution).
2. **Run the official DLSS5-Feeder installer on `PsiOps.exe`.** Get [Install-DLSS5Feeder.ps1](https://github.com/jlrouzies-fr/DLSS5-Feeder/blob/main/tools/Install-DLSS5Feeder.ps1), put it next to the game, and run:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\Install-DLSS5Feeder.ps1 .\PsiOps.exe -Consumer OptiScaler
   ```
   To use NVIDIA-signed runtimes you already have, add `-DlssNrDll "C:\path\nvngx_dlssnr.dll" -DlssDll "C:\path\nvngx_dlss.dll"`.
3. **Run the fix pack.** Download `Psi-Ops-DLSS5-FixPack.zip` from [Releases](https://github.com/Plicerin/Psi-Ops-DLSS5/releases), extract it next to `PsiOps.exe`, and run:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\Apply-PsiOpsDLSS5Fixes.ps1 -Test
   ```
   `-Test` runs the helper's self-test. It should end with `300/300 evaluates succeeded`.

   Add `-TestedLook` to also apply the DLSS 5 look used for the page's captures. It sets these in `host64\OptiScaler.ini` `[DlssNr]`, after saving a backup:

   | Setting | Value |
   | --- | --- |
   | Preset | 1 |
   | Style | 2 |
   | Intensity | 1.36 |
   | LocalStructure | 1.21 |
   | LocalTone | 1.2 |
   | SkinStructure | 0.82 |
   | TransferStrength | 1.22 |

   Without it, the installer's defaults (`auto`) stay. You can change these later in the feeder's panel (Alt+C).
4. **Start the game with `Start-PsiOps.cmd`.** You can make a desktop shortcut to it. It checks that both settings are still in place, puts them back if a dgVoodoo or Feeder reinstall reset them, then starts `PsiOps.exe`. Starting `PsiOps.exe` directly works too. The game opens in a window, and a "DLSS 5 Feed host" window opens beside it, which is expected. Press <kbd>Alt</kbd>+<kbd>C</kbd> in the game for the feeder's panel.
5. **Turn on Smooth Motion in the NVIDIA App** for smoother motion. DLSS 5 costs a lot of frame rate here (25–40 fps on an RTX 5070), and Smooth Motion is the driver's own frame generation for DirectX 11 and 12 games. Through dgVoodoo, Psi-Ops runs on DirectX 11.

   **Where to find it:**
   1. Open the **NVIDIA App** → **Graphics** → **Program settings** tab → choose **Psi-Ops**. If it isn't listed, click **Add** and pick `PsiOps.exe` in the game folder.
   2. Scroll down to **Driver settings**, switch **Smooth Motion** on, and apply. If the app asks you to restart, do so before playing.

   It needs a GeForce RTX 50 or RTX 40 series card, a current driver and NVIDIA App. Smooth Motion makes motion look smoother. It doesn't make the game respond faster, and it adds a little input lag. Expect more visual artifacts when the frame rate is low, especially in combat. With this setup it hasn't been measured yet.

## About the NVIDIA runtimes

By default the DLSS5-Feeder installer downloads a modified `nvngx_dlssnr.dll` (310.8 "Lecram") that is not NVIDIA-signed.

The tested setup used NVIDIA's own signed 310.9.16 runtimes instead, taken from a game that ships them. Some other copies found online had been tampered with.

Whichever copy you use, check its signature:

```powershell
Get-AuthenticodeSignature .\host64\nvngx_dlssnr.dll | Format-List Status, SignerCertificate
```

## Checking that it works

- **Feeder version:** line 1 of `dlss5-feed.log` in the game folder names it.
- **Proof the neural pass runs:** `host64\OptiScaler.log` shows a `DLSS-NR GPU window … model mean` line.
- **False alarm:** the host's log may say the consumer "did not intercept". With this OptiScaler build that can be ignored; the OptiScaler line above is the real check.

## Uninstall

- `.\Apply-PsiOpsDLSS5Fixes.ps1 -Restore` puts back the files the fix pack changed.
- To remove DLSS5-Feeder, dgVoodoo2 and ReShade, follow the DLSS5-Feeder README. Its installer backs up every file it replaces.

## Known issues

- The game can reset its own `GameConfig.ini` to defaults. This is a bug in the game, unrelated to this setup.
- Psi-Ops crashed once during testing, in heavy combat. The crash was in the game's own sound-streaming code: it read an audio stream that had already been freed. It's a bug in the game, but the low frame rate under DLSS 5 may make it more likely.
- A blank white rectangle sometimes appears near the top right of the screen, with DLSS 5 on or off. Opening the pause menu (Esc) and returning clears it. The cause is still being investigated.

## Credits

Psi-Ops: The Mindgate Conspiracy belongs to its respective owners. The other components are by their authors:
- DLSS5-Feeder: jlrouzies-fr
- OptiScaler and its DLSS-NR forks: their authors
- ReShade: crosire
- dgVoodoo2: Dege
- Widescreen Fix: ThirteenAG

None of these components are redistributed here. DLSS is a trademark of NVIDIA; this project is not affiliated with NVIDIA.

The page font is Barlow Condensed (SIL Open Font License, see `media/type/OFL.txt`).
