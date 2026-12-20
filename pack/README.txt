Psi-Ops DLSS 5 fix pack
=======================

Full guide: https://plicerin.github.io/Psi-Ops-DLSS5/

Run the official DLSS5-Feeder installer on PsiOps.exe first:
  https://github.com/jlrouzies-fr/DLSS5-Feeder/blob/main/tools/Install-DLSS5Feeder.ps1

Then extract these files next to PsiOps.exe and run:
  powershell -ExecutionPolicy Bypass -File .\Apply-PsiOpsDLSS5Fixes.ps1 -Test

  Apply-PsiOpsDLSS5Fixes.ps1  sets dgVoodoo to windowed and host_window=3,
                              checks the NVIDIA runtime signatures.
                              -Test        runs the helper's self-test
                              -TestedLook  applies the DLSS 5 look from the page's captures
                              -Restore     puts back the files it changed
  Start-PsiOps.cmd            launcher: checks both settings, fixes them if a reinstall
                              reset them, then starts PsiOps.exe.

Optional: turn on Smooth Motion for PsiOps.exe in the NVIDIA App
(Graphics > Program settings > Psi-Ops > Driver settings > Smooth Motion).
