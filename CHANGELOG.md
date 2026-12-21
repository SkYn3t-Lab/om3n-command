# Changelog

Each version's entry is its release notes. The newest is first, and `om3n-command.ps1 selftest` checks that it is
the version the app itself reports (`om3n-command.ps1 version`).

## 1.0.5 (2026-12-21)

- A processor setting written at the value it already has is no longer sent to Intel's service, which answered it
  with "did not attempt", so the change journal marked every sign-in's processor lines as failed. The line now says
  the control is already at that value.
- Raising a turbo ratio made Intel's service raise the processor power limit as well (125 W to 155 W on the PC it
  was measured on). The app now puts the power limit back to what it was, the way it already puts back Vmax Stress.

## 1.0.4 (2026-12-21)

- Monitor color profiles, on Home and on the Displays page: **AMD** puts every monitor on the graphics driver's
  own picture, **Om3n** on yours. The Om3n picture is kept per monitor by its serial number, so it follows a
  monitor when the cables or the order of the monitors change, and it is put back a minute after every sign-in
  (one `display om3n` line on the sign-in list). Each color slider moved on Displays is kept in the Om3n picture.
  Switching to AMD keeps the Om3n picture for later. The per-display lines 1.0.3 wrote are taken over into it.
- `om3n-command.ps1 display om3n` and `display amd` do the same from the command line.
- The lighting looks on Home and on the Lighting page are a selector now: only the look being held is lit.
  Every look button used to be drawn filled, so next to the monitor color profiles all of them read as selected.

## 1.0.3 (2026-12-21)

- A picture setting changed on the Displays page (brightness, contrast, color strength, tint or warmth) now
  goes into the sign-in list once the driver accepts it, one line per display and setting, and comes off it
  when the slider is back at the driver's normal value. A clean driver install or AMD's Cleanup Utility puts
  the driver's defaults back; the app now sets your values again a minute after the next sign-in.

## 1.0.2 (2026-12-19)

- With "OMEN Gaming Hub and AMD Software start with Windows" off, a driver install no longer turns them back on for
  good. AMD's installer registers AMD Software's sign-in tasks again, and Windows Update's HP component update sets
  HP's services back to automatic; a guard task now turns them off again when Windows starts and 30 seconds after
  either kind of install, and closes the copies that started. It acts only when something came back, writes each
  time it acts to `om3n-command-vendor-guard.log`, and is removed when the switch is turned on.

## 1.0.1 (2026-12-02)

- The sign-in list's log (`om3n-command-startup.log`) keeps earlier runs, the newest 3000 lines, instead of only the
  latest one. The run after an unclean shutdown, when Intel's tuning service has put every processor setting back to
  stock, can now still be read days later. `om3n-command.ps1 startup run` still prints only the run it just made.

## 1.0.0 (2026-11-21)

The first release.

- A Setup that installs Om3n Command, or updates it, and adds it to the Start menu, the desktop and Settings > Apps,
  where Uninstall removes it and offers to delete your settings, logs and recorded readings as well.
- The app starts with Windows as an icon in the notification area and opens with no administrator prompt.
- Any HP OMEN desktop with an Intel processor and an AMD Radeon card: the app reads the processor, the graphics card
  and the limits each reports when it starts, and every range, scale and default comes from that PC.
- Voltages, speed limits and the graphics power limit are changed in exact steps within what the hardware allows,
  with Apply; an undervolt goes no further than 150 mV and moves at most 25 mV per change, and a voltage change puts
  the previous value back by itself unless it is kept within 15 seconds.
- Eleven pages: Home, Fans, Lighting, Processor, Graphics, Displays, Games, Sensors, Logging, Alerts and Activity.
- Case fans: Quiet, Balanced and Performance through the BIOS, and Om3n, which switches between them by processor
  temperature.
- Case and memory lighting through the lighting controller and the BIOS, and the graphics card's own light on
  RX 7900 XTX reference cards, with two built-in looks (Om3n, the default, and Dark, every light off), your own saved looks, effects, the sign-in screen and sleep.
- Processor top speed by busy cores, undervolt and power limit through Intel's tuning service, without Intel's library.
- Radeon features, power and clock limits, undervolt, the fan curve and 3D settings through AMD's driver interfaces,
  without AMD Software running.
- Each monitor's picture settings through the driver, and its own menu over DDC/CI, including HP's gaming settings on
  an OMEN monitor.
- Graphics settings of ARC Raiders (Steam, Epic and Xbox app copies) and Battlefield 6 (EA app and Steam copies) from each game's own file, with a tuned set, Apply and Revert.
- A recorder that keeps 14 days of readings, crash reports after an unclean shutdown, temperature alerts, and Hold my
  settings, which puts back what another program changed.
- Tested on AMD Software: Adrenalin Edition 26.11.2 (driver 32.0.32029.2010). Radeon Super Resolution is offered only while AMD
  Software is running.
