# Orbit-Okabe

An **unofficial** portable Windows build of [Orbit](https://github.com/Yasine8710/orbit) (a ring menu at the cursor
that sends selected text to the AI provider you choose), made from one pinned upstream commit:
`fcfb635aa32647010ea5645e5b83fa1fc41ac3af` (`rs-v1.0.9`).

This repo holds only the build recipe. Orbit is MIT, © its author; its licence and the fonts' licences are in the zip.
Not affiliated with or endorsed by Orbit or its author.

## What is different from the official exe

- **No updater.** The check, the download and the silent install are taken out. Watch upstream's releases yourself.
- **Asks before the first send everywhere.** Upstream asks once per provider address for the ring's actions. Here chat,
  read aloud, translate-and-read and voice transcription ask too. "Test connection" and computer control's own steps
  don't.
- **Computer control** (off by default) refuses terminals, the registry editor and similar tools. This lowers the risk;
  it does not remove it.
- API keys in environment variables are ignored; only keys entered in Settings are used.
- **WebView2's own background connections are switched off.** Microsoft's component otherwise contacts Microsoft at
  every start.
- `serde_json` is 1.0.157 instead of 1.0.154 (security fixes).
- Own name and icon colour (`Orbit-Okabe.exe`, teal #33D5CA). The program's theme is unchanged.

## Use

Unzip and run `Orbit-Okabe.exe`. Settings and keys stay in `data` beside it; keep `portable.txt`. It needs Microsoft's
WebView2 runtime. The build is not code-signed, so SmartScreen warns.
