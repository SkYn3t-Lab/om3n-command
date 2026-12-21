# Om3n Command: the manual

Every command and option of Om3n Command. For what it is, what it needs and how to install it, see the
[README](../README.md). Everything the app does is also a command of `om3n-command.ps1`, its command line; the
commands below are typed in PowerShell as administrator, in `C:\Program Files\Om3n Command\app`.

At start the app reads what the PC has (`om3n-command.ps1 state hardware`): the processor and its critical
temperature, the graphics card with the ranges its driver gives, and which of HP's interfaces answer. A control the
PC does not answer is not shown: no Fans page without HP's BIOS interface, no Lighting page without the lighting
controller or the BIOS, no memory speed without the BIOS memory profiles, and no Om3n fan mode without HP's processor
thermal zone.

## Where everything is

```
C:\Program Files\Om3n Command\      the app; only an administrator can change it
  Om3n Command.exe   the app; the shortcuts start it
  install.ps1  repair.ps1  uninstall.ps1
  README.md  LICENSE
  docs\       the manual
  app\        the tool (om3n-command.ps1), the window and everything they call
  tools\      checks and measurements you run by hand
  assets\     the icon
  defaults\   the app's own lighting looks (Om3n and Dark)

C:\ProgramData\SkYn3tLab\            yours; never replaced by an install. Only Administrators and Windows can change it; you can read it, other accounts cannot
                                    (every user can read it, except the recorded readings and the temp folder)
  om3n-command-lights.json            the lighting looks you saved
  om3n-command-startup.txt            the sign-in list
  om3n-command-*.json / .txt / .log   other settings, and the logs
  om3n-command-games\                 a game's settings file as it was before the first Apply (for Revert)
  telemetry\                          recorded readings and crash reports
```

The download also holds the builders and source images of the icon, the artwork and the README's pictures (`assets\`), and
`examples\om3n-command-startup.txt`, one PC's sign-in list as an example. None of those is installed.

## Start it

**The app** is already running: it starts at sign-in as an icon in the notification area (by the clock). Click the
icon, or open Om3n Command from the Start menu or the desktop, and the window opens, with no administrator
prompt. Closing the window leaves the app running in the notification area, where it keeps recording; right-click
the icon for the fan setting or **Quit**. The icon's tip shows the processor and graphics temperatures.

```powershell
.\om3n-command.ps1 app        # is it set to start at sign-in, is it running
.\om3n-command.ps1 app off    # stop starting it at sign-in ("app on" puts that back)
```

With `app off`, the shortcuts still start it, and Windows asks for administrator rights.
The window opens the size and place it was closed at (kept in
`C:\ProgramData\SkYn3tLab\om3n-command-window.json`); the first time, at 85% of the screen.

| Page | What you do there |
|---|---|
| Home | On the right, the settings changed most: the case fan setting, the processor undervolt, the graphics undervolt, the graphics card's fan curve (drag a point; it is sent when you let go), the fan stop, the monitor color profile (AMD or Om3n), your saved lighting looks and the settings in force (the same commands as their own pages; applied changes go into the sign-in list). On the left (above, in a narrow window), a live telemetry console, refreshed every second: one row per reading with its last three minutes as a chart, drawn as the Logging page draws its own (a scale at the left, a mark every 30 seconds, the warning value as a dashed line). Processor temperature, load and clock, power; graphics temperature, hotspot, memory temperature, load and clocks, power and fan, frames per second and the longest frame of the second, graphics memory; memory, network, drive activity. Below: the settings in force (fans, undervolt, top speed, power limit, drive temperature) and your saved lighting looks. Each line is green while its reading is in a reasonable range, amber from its warning value and red from its danger value; a reading with no limit (load, network, drive activity) is gray. The value itself turns amber, then red, the same way. The scales and limits are this PC's own: the processor's critical temperature, the ranges the graphics driver gives each reading, the card's memory size, and the temperatures set on the Alerts page; memory turns amber at 85 % and red at 95 % full. Power has no line, because no interface reports the cap the firmware actually holds |
| Fans | Pick Quiet, Balanced, Performance or Om3n (`fan auto`, which switches between the three by processor temperature), and set the two temperatures Om3n uses (they are remembered) |
| Lighting | Press a saved look (the one in force is lit), or give each light a color and an effect; save what you set as a new look. Below: brightness, direction and more colors per light; what each light shows while the PC sleeps; and the two live effects (color by temperature or load, pulse with the sound), with Stop |
| Processor | The top speed at each number of busy cores (from the lowest speed Intel's service accepts to the processor's own top factory speed, 100 MHz a step), the undervolt, a switch that puts it back at every sign-in, and the memory speed for the next restart (it asks before sending; the BIOS retrains the memory at that restart) |
| Graphics | On/off switches for the Radeon features, sliders for sharpening and the frame rate limit (each across the range the driver gives), the power limit and the undervolt. Below: the clock and current limits (move a slider, then press Set; nothing is sent until you do), the 3D settings (V-Sync, anti-aliasing, anisotropic filtering, tessellation) and a button that clears the shader cache |
| Displays | The monitor color profile (AMD or Om3n), then brightness, contrast, color strength, tint and warmth for each monitor, plus scaling and HDR, then each monitor's own menu over DDC/CI |
| Sensors | Every reading the PC offers without a driver of its own, live, one row each: its value now and the lowest, highest and average seen, with a button to start those again. The processor (temperature, load, clock, power), each processor thread's load and clock, the graphics card (temperatures, clocks, voltage, power, fan, memory, and the driver's other sensors under AMD's own names), memory, network and drive. Not there, because Windows offers them only through a kernel driver: a temperature per core, the motherboard's voltages, the case fans and the pump |
| Logging | What the recorder wrote down, as one line per reading over the last hour, 6 hours, 24 hours or 7 days, with lowest, average and highest; each line takes the color of its highest value in the time shown (green, amber, red, or gray for a reading with no limit); unclean shutdowns marked in red; the hottest moment of each reading; the crash reports and graphics driver reset reports. Live: the charts are read again every 5 seconds for the last hour and every 30 seconds for the longer spans |
| Alerts | The temperature alerts: on or off for each reading, the two temperatures each alerts from, how long a reading must stay there and how long the app stays quiet afterwards |
| Activity | Every command the app has run and what came back |

Everything the app does is one `om3n-command.ps1` command, so anything below can also be typed. If something does not
work, the bar at the bottom says so and the Activity page has the details.

Only one window runs at a time: starting the app again brings the open one to the front. A command that has not
finished after 60 seconds is stopped and reported.

`om3n-command.ps1` ends with exit code 0 when the change was made, 2 when the PC refused it (out of range, not
supported), and 1 when the command itself failed. The app goes by that code, not by the wording of the output.
`om3n-command.ps1 state` prints everything the app's pages show (fan selection, processor controls, graphics sensors,
settings and features, the sign-in list) as one JSON document; `state cpu` and `state gpu` print one part. A part
that could not be read is named in its `errors` list.

**The command line:** open PowerShell as administrator in `C:\Program Files\Om3n Command\app`.

```powershell
.\om3n-command.ps1 status
```

If PowerShell refuses to run the script, start it as
`powershell -ExecutionPolicy Bypass -File .\om3n-command.ps1 status`.

## Files

As installed, by folder (see "Where everything is").

| File | What it is |
|---|---|
| `app\om3n-command.ps1` | The tool. Every command goes through it |
| `Om3n Command.exe` | The app. Built from `app\om3n-command-host.cs` when it is installed |
| `app\om3n-command-start.js` | Starts the app for its two tasks (at sign-in, and opening with no prompt), after taking the .NET runtime settings out of the environment, so none set for your account loads into the app |
| `app\om3n-command-ui.ps1` | The app's window and notification-area icon |
| `app\om3n-command-dash.cs` | The Home page's live readings (the app compiles it when it starts) |
| `app\om3n-command-lib.ps1` | Shared by the app and the probes: loads the readings, reads the fan selection |
| `assets\om3n-command.ico` | The app's icon |
| `app\om3n-command-shortcut.ps1` | Puts the `Om3n Command` shortcuts on your desktop and in the Start menu (run once, as administrator) |
| `app\om3n-command-page-more.ps1` | The extra controls on the Fans, Lighting, Processor and Graphics pages |
| `app\om3n-command-hid.ps1` | Sets the four case lighting zones by writing to the lighting controller directly (no HP software) |
| `app\om3n-command-color.ps1` | The monitor color profiles, AMD and Om3n, and your kept picture |
| `app\om3n-command-hold.ps1` | Hold my settings: decides what to put back when OMEN Gaming Hub replaces a setting |
| `app\lights-at-boot.ps1` | Applies a saved lighting look when Windows starts, before sign-in (`on <look>`, `off`) |
| `tools\gpu-reset-dumps.ps1` | Opens the newest graphics driver reset dumps with the Windows debugger and prints what each says |
| `tools\dash-reopen-test.ps1` | Checks that the live readings reconnect to the graphics driver after it is closed and reopened |
| `app\om3n-command-history.ps1`, `app\om3n-command-page-history.ps1` | The Logging and Alerts pages and the temperature alerts |
| `app\om3n-command-page-sensors.ps1` | The Sensors page |
| `app\om3n-command-games.ps1`, `app\om3n-command-page-games.ps1` | What each supported game keeps on disk and the tuned set (the `game` command reads it), and the Games page |
| `C:\ProgramData\SkYn3tLab\om3n-command-lights.json` | The lighting looks you saved (see below) |
| `C:\ProgramData\SkYn3tLab\om3n-command-startup.txt` | Commands run at every sign-in (see "At every sign-in") |
| `tools\undervolt-abtest.ps1` | Measures what the voltage offset does: the same load at 0, -100 and 0 mV, with power, temperature and clock (loads 4 cores for about 5 minutes) |
| `tools\gpu-sensor-sample.ps1` | Samples the graphics card's own sensors for a set time, with min / average / max |
| `tools\lag-probe.ps1` | Measures whether a read or a change stalls the whole PC (`-FanWrite` times the fan mode call, re-sending the mode in force) |
| `app\om3n-command-live.ps1` | Live readings for the fed lighting effects (vitals, audio) |
| `app\cpu-tune.ps1` | CPU tuning through Intel's tuning service |
| `app\radeon-read.ps1` | Radeon sensors and tuning settings |
| `app\radeon-set.ps1` | Sets one Radeon tuning setting |
| `app\radeon-features.ps1` | Anti-Lag, Boost, Image Sharpening, Chill, frame-rate target |
| `app\radeon-adlx.ps1` | Super Resolution, Fluid Motion Frames, 3D settings, VSR |
| `app\radeon-display.ps1` | Per-display settings |
| `app\om3n-command-blackbox.ps1` | The black box: what the app uses to record readings and write crash reports (see "Logs") |
| `app\run-interactive.ps1` | Runs a script in the desktop session when you are signed in remotely (the processor, graphics and display commands only work there) |
| `install.ps1`, `repair.ps1`, `uninstall.ps1` | See "Install, update, repair, uninstall" in the README |
| `app\om3n-command-check.ps1` | Reads every installed script with PowerShell's parser and prints each file's SHA256 |
| `tools\timing-probe.ps1` | Times how long the tool's commands take |

## Fans

The BIOS has exactly three fan modes and nothing finer. The fan selection is one of four:

```powershell
.\om3n-command.ps1 fan quiet
.\om3n-command.ps1 fan normal      # what Gaming Hub calls Balanced
.\om3n-command.ps1 fan turbo       # what Gaming Hub calls Performance
.\om3n-command.ps1 fan auto        # picks among the three from the CPU temperature
```

`fan auto` starts a hidden background process that checks the processor temperature every 5 seconds: Quiet below 50 C,
Turbo from 75 C, Normal in between, and it steps back down only 5 C below each threshold, and only once the
temperature has stayed there for 60 seconds (`-DownAfter`). Going up is immediate. The wait is there because every
fan mode change stops the whole PC for about a third of a second: the BIOS does that, and nothing in Windows can
shorten it (`tools\lag-probe.ps1 -FanWrite` measures it). Fewer changes is the only cure.
Change the thresholds with `-QuietBelow`, `-TurboAbove` and `-Hysteresis`:

```powershell
.\om3n-command.ps1 fan auto -QuietBelow 45 -TurboAbove 70
```

The automatic selection runs until you choose quiet, normal or turbo. Choosing it adds its line to the sign-in list,
so it starts again at every sign-in; choosing a fixed setting takes the line off. Its mode changes are logged to `C:\ProgramData\SkYn3tLab\om3n-command-auto.log`, and
`status` shows which selection is in force.

The BIOS cannot report the fan mode, so the tool remembers the last mode it set. If OMEN Gaming Hub sets a mode
afterwards, the tool does not see it.

## Lighting

Zones: `Logo`, `InternalBar`, `FrontFan`, `CpuFan` (the case) and `Ram`.

```powershell
.\om3n-command.ps1 light CpuFan 255 5 10                               # static color: red green blue, 0-255
.\om3n-command.ps1 light FrontFan 255 10 255 -Effect breathing -Speed slow
.\om3n-command.ps1 light Logo -Effect cycle -Theme galaxy
.\om3n-command.ps1 light Logo -Effect wave -Theme omen
.\om3n-command.ps1 light CpuFan -Effect cycle -Colors '255,0,0;0,255,0;0,0,255'
.\om3n-command.ps1 light CpuFan -Effect off
.\om3n-command.ps1 light Ram 255 5 5 -Effect breathing -Brightness 50
```

| Option | Values |
|---|---|
| `-Effect` | `static` (default), `breathing`, `cycle`, `blinking`, `wave`, `spiral`, `vitals`, `audio`, `off` |
| `-Theme` | `galaxy`, `volcano`, `jungle`, `ocean` (built into the controller); `omen`, `unicorn`, `arcane`, `valorant`, `hyperx` (Gaming Hub's color lists) |
| `-Speed` | `slow`, `medium`, `fast` |
| `-Brightness` | `0`, `25`, `50`, `75`, `100` |
| `-Direction` | `0` or `1`, for wave and spiral |
| `-Colors` | several colors for an animated effect: `'r,g,b;r,g,b;...'` |
| `-State sleep` | sets what a case zone shows while the PC sleeps |
| `-Simulate` | prints what would be sent and sends nothing |

The RAM has static, breathing, cycle, blinking, wave and off. Its color cycle and its themed wave use built-in
colors, and it has no spiral.

Two effects follow something live and run for `-Seconds`, after which the zone keeps the last frame:

```powershell
.\om3n-command.ps1 light FrontFan -Effect vitals -Source cputemp -Preset 1 -Seconds 600
.\om3n-command.ps1 light FrontFan 255 5 10 -Effect audio -Band bass -Seconds 600
```

`-Source` is `cputemp`, `cpuload`, `gputemp` or `gpuload`. `-Band` is `level`, `bass` or `treble`.

OMEN Gaming Hub does not know about colors set here. While it is installed it re-sends its own stored colors
when you unlock the PC.

### Lighting profiles

A profile is a name and one line per zone, each line being what you would type after `light`. The app's own
looks (Om3n, the default, and Dark, every light off, the graphics card's included) come with it in
`defaults\om3n-command-lights.json` in the install folder and are updated with the app; the ones you save live in
`C:\ProgramData\SkYn3tLab\om3n-command-lights.json`. A look you save always wins: saved under the name of one of the
app's own, it replaces that one for you.

The graphics card's own light takes one line, `Graphics -Effect off`, on cards with the lighting controller
of AMD's RX 7900 XTX reference design. A look without that line puts the card back on the lighting saved on the
card, which you set in AMD's own lighting program; the app never changes what is saved there.

```powershell
.\om3n-command.ps1 lights              # list the profiles
.\om3n-command.ps1 lights Om3n        # apply one
```

**Om3n** is the look a new install starts with:

| Zone | Color (red, green, blue) |
|---|---|
| Logo | 113, 15, 250 |
| InternalBar | 113, 15, 250 |
| FrontFan | 255, 10, 255 |
| CpuFan | 255, 5, 10 |
| Ram | 255, 5, 5 |

To add a profile, add a name and its lines to the file:

```json
{
  "Om3n": ["Logo 113 15 250", "InternalBar 113 15 250", "FrontFan 255 10 255", "CpuFan 255 5 10", "Ram 255 5 5"],
  "Night": ["Logo 20 0 40", "InternalBar 20 0 40", "FrontFan -Effect off", "CpuFan -Effect off", "Ram 20 0 40 -Brightness 25"]
}
```

## CPU tuning

Through Intel's tuning service (the same backend Gaming Hub uses), with no Intel library.

```powershell
.\om3n-command.ps1 cpu                              # every control: default, active, boot and proposed value, range
.\om3n-command.ps1 cpu -ControlId 0x61 -Value 47    # set one control
```

Max turbo ratio by active cores: `0x1D` (1 core), `0x1E`, `0x1F`, `0x20`, `0x2A`, `0x2B`, `0x60`, `0x61` (8 cores).
The service decides what it accepts. A change that would need a restart is discarded, not applied. After a set
the tool lists every control that changed.

### Changing a risky setting

Voltages, the processor's speed limits and the graphics power limit are never dragged. Each has minus and plus
buttons that move a proposed value one step (5 mV for a voltage, 100 MHz for a speed, 1 % for power), the current
value beside it, the allowed range under it, **Apply** and **Stock**. The range is what the hardware reports, and an
undervolt goes no further than 150 mV below stock and moves at most 25 mV per change. After a voltage change the app
asks **Keep** or **Go back now**; with no answer in 15 seconds it puts the previous value back by itself, as Windows
does after a new screen resolution. Only a kept processor undervolt goes into the sign-in list.

### Undervolt

The voltage offset is control `0x22` (core) and `0x4F` (ring), in millivolts, 0 at factory. Setting the core offset
moves the ring offset with it:

```powershell
.\om3n-command.ps1 cpu -ControlId 0x22 -Value -90
```

Lower runs cooler; `tools\undervolt-abtest.ps1` measures by how much on your PC (the same load at 0, -100 and
0 mV, with power, temperature and clock). Too low makes the PC crash or freeze. The offset is not stored in the BIOS, so a restart always comes back at 0: a bad value cannot stop the PC
from starting.

Intel's service log may report `OcMailboxTuning reported DidNotAttempt` for a voltage write. That line does not
mean the offset was refused: the measurement above shows whether it applies.

### At every sign-in

Because a restart drops the offset (and any turbo ratio change), `startup` re-applies a list of commands one
minute after you sign in:

```powershell
.\om3n-command.ps1 startup         # is it on, what it runs, how the last run went
.\om3n-command.ps1 startup on      # register the sign-in task
.\om3n-command.ps1 startup off     # remove it
.\om3n-command.ps1 startup run     # run the list now
```

The list is `C:\ProgramData\SkYn3tLab\om3n-command-startup.txt`, one line per command, each being what you would type after `om3n-command.ps1`.
A processor undervolt you keep (see Changing a risky setting, below) rewrites it. Each run is logged to `C:\ProgramData\SkYn3tLab\om3n-command-startup.log`. If an undervolt ever makes the PC
unstable right after sign-in, you have one minute to run `startup off`.

Everything the app runs, and what came back, is also kept in `C:\ProgramData\SkYn3tLab\om3n-command-app.log`, so an
error can still be read after the app is closed.

Applying a processor voltage offset can move the processor's sustained power limit as a side effect. The tool lists every control an apply changed, so read that list; a `cpu -ControlId 0x30 -Value 125` line
after the offsets on the sign-in list holds the limit at 125 W.

### After a crash

If the PC went down without a clean shutdown (a freeze, a reset, a blue screen) since the last sign-in, an
undervolt is the first suspect. So at that sign-in the undervolt lines of the list (processor, processor cache
and graphics undervolt) are held back once, everything else in the list still runs, and Home shows a
notice with two buttons: **Put it back now**, or **Take it off the sign-in list**. If you do nothing, the undervolt
returns at the next sign-in.

```powershell
.\om3n-command.ps1 startup run -Simulate                 # what the next sign-in would do, and why
.\om3n-command.ps1 startup run -Simulate -PretendCrash   # the same, as if the PC had just crashed
.\om3n-command.ps1 startup restore                       # put the held lines back now
.\om3n-command.ps1 startup drop                          # take them off the list
```

## Hold my settings

OMEN Gaming Hub sends its own fan setting when you unlock the PC and its own lighting when it starts and at unlock
(processor settings only from its own tuning page). With **Hold my settings** on (Home, bottom right; on by default), the app puts yours back: the fan setting
and the look you last applied 5 seconds after an unlock and a minute after the app starts, and the undervolt and
graphics lines of the sign-in list whenever a check every 5 minutes finds a different value in force. A setting is
put back at most once every 2 minutes, and after 3 times in 10 minutes the app stops and says so in its log
(`HOLD stopped for ...`) rather than pull back and forth. Undervolt lines held back after a crash are not put back.

A graphics driver reset (the screen freezes, goes black for a moment and the game closes) puts the card back to its
stock voltage and hands the fan back to the card. The app then holds a graphics undervolt from the sign-in list back,
says so on Home, and returns it at the next sign-in; and it sends your fan curve again (also once each time the app
starts, since it cannot tell then who is running the fan). The live readings reconnect
to the card on their own. `tools\gpu-reset-dumps.ps1` prints what Windows recorded for the newest resets.
Each reset also gets a report, within one reading of it: `C:\ProgramData\SkYn3tLab\telemetry\reset-<time>.txt`
(the readings for three minutes before it, what was set, what was running; the newest ten
are listed on the Logging page), and a
`RESET` line in the app's log.
Fans on Om3n (`fan auto`) are left alone. Kept in `C:\ProgramData\SkYn3tLab\om3n-command-hold.json`.

## Temperature alerts

When the processor, the graphics hotspot, the graphics memory or the system drive stays at or over its limit for
30 seconds, the icon by the clock shows a notice and the app log gets a line. It does not repeat for 15 minutes
unless the reading reaches the stronger limit, and it re-arms once the reading is 5 C under the limit. Limits (first
/ stronger): processor 80 / 90 C, hotspot 100 / 105 C, graphics memory 90 / 100 C, drive 84 / 88 C (the drive's own
warning and critical temperatures). Change them, switch all alerts off, or switch one reading's alert off (the switch beside it), on the
Alerts page. The only other notice the app shows is "still running", once per run when you first close its window;
its switch is in the same place. Kept in
`C:\ProgramData\SkYn3tLab\om3n-command-alerts.json`.

## Radeon

```powershell
.\om3n-command.ps1 gpu                                         # sensors, tuning settings, feature states
.\om3n-command.ps1 gpu -Setting POWER_PERCENTAGE -Value 5      # one tuning setting; the driver's range is enforced
.\om3n-command.ps1 gpu -Setting FAN_CURVE_SPEED_3 -Reset       # back to the driver's default
.\om3n-command.ps1 gpu -Feature antilag -Enable 1
.\om3n-command.ps1 gpu -Feature sharpen -Enable 1 -Value 70
.\om3n-command.ps1 gpu -Feature framecap -Enable 1 -Value 144
.\om3n-command.ps1 gpu -Setting vsync -Value 3
.\om3n-command.ps1 gpu -Setting shadercache -Reset             # games rebuild their shaders on next launch
```

| Group | Names |
|---|---|
| Tuning (`-Setting`) | `POWER_PERCENTAGE`, `GFXCLK_FMAX`, `GFXCLK_FMIN`, `UCLK_FMAX`, `OD_VOLTAGE`, `TDC_PERCENTAGE`, `FAN_ZERORPM_CONTROL`, `FAN_CURVE_TEMPERATURE_1`..`5`, `FAN_CURVE_SPEED_1`..`5` |
| Features (`-Feature`) | `antilag`, `boost`, `sharpen`, `chill`, `framecap`, `rsr` (Radeon Super Resolution), `afmf` (Fluid Motion Frames) |
| 3D settings (`-Setting`) | `chill` (0 or 1), `chillmin`, `chillmax` (30 to 300; set them while Chill is on, the driver refuses the range while it is off; with Fluid Motion Frames on, Chill is the frame cap AMD names for it, so turn it on after Fluid Motion Frames and set both to the panel's rate), `enhancedsync`, `vsync`, `aamode`, `aalevel`, `aamethod`, `maa`, `af`, `aflevel`, `tessmode`, `tesslevel` |

AMD Software may keep showing its own defaults after a tuning change made here.

**Graphics undervolt.** `OD_VOLTAGE` is the highest voltage the chip may use, 700-1150 mV, stock 1150. For example:

```powershell
.\om3n-command.ps1 gpu -Setting OD_VOLTAGE -Value 1100
.\om3n-command.ps1 gpu -Setting OD_VOLTAGE -Reset     # back to 1150
```

Home and the Graphics page show it as an undervolt in mV below the card's stock voltage, within what the driver allows and no further than 150 mV, and a change you keep goes into the sign-in list.

**Graphics fan curve.** Five temperature / speed points, written together; the card follows its hotspot
temperature:

```powershell
.\om3n-command.ps1 gpu -FanCurve 30,23,50,38,67,53,85,68,95,100   # AMD's own curve
```

Writing a curve, even AMD's own, moves the fan from the card's automatic control onto the curve;
`.\om3n-command.ps1 gpu -FanCurve reset` hands it back. On Home the fan has three profiles: **Automatic** (the card
decides, as from the factory), **AMD** (AMD's curve, which ramps from 30 C and so is rarely silent) and **Om3n** (the tuned one, AMD's curve with its two faults removed: the lowest speed up to 60 C, so idle is quiet, then one even ramp to full speed at 95 C with no jump at the end). Dragging a point changes Om3n's curve; pressing Om3n puts its own back. A curve profile is put back at every
sign-in, since after a restart the card is on Automatic again.
Too low shows up as a game crash or the screen freezing for a moment. `tools\gpu-sensor-sample.ps1` samples the card's own
voltage, clock, temperatures and power for a set time (run it in the desktop session while a game runs) to judge it.

## Displays

```powershell
.\om3n-command.ps1 display                                              # every connected display and its settings
.\om3n-command.ps1 display -Display 0 -Set saturation -Value 160
.\om3n-command.ps1 display -Display 0 -Set vsr -Value 1
```

`-Set` is one of `brightness`, `contrast`, `saturation`, `hue`, `temperature`, `gpuscaling`, `hdr`, `colordepth`,
`pixelformat`, `vsr`, `freesync`, `integerscaling`. Setting `hdr`, `colordepth` or `pixelformat` blanks the
screen for a moment. Two monitors of the same model have the same name, so check which number is which before you change one.

### Color profiles

```powershell
.\om3n-command.ps1 display om3n      # every monitor on your picture
.\om3n-command.ps1 display amd       # every monitor on the graphics driver's own picture
```

Two color profiles sit on Home and at the top of the Displays page. **AMD** puts the brightness, contrast, color
strength, tint and warmth of every monitor at the graphics driver's own values. **Om3n** puts your picture on: the
values you set, kept per monitor by its serial number in `om3n-command-color-om3n.txt`, so the picture follows a
monitor to another cable or another place in the order. A color slider moved on Displays (or a `-Set` of one of
those five with the command above) is kept in the Om3n picture once the driver accepts it, and a value back at the
driver's own is taken out; moving one while AMD is in use switches to Om3n and puts the rest of your picture on too.
While Om3n is in use, the sign-in list holds one `display om3n` line, so a driver reinstall or reset, which puts
the driver's own values back, is undone a minute after the next sign-in. Switching to AMD takes the line off and
keeps your picture for later. The per-display lines version 1.0.3 put on the sign-in list are taken over into the
picture the first time.

### The monitor's own menu

```powershell
.\om3n-command.ps1 monitor                                              # every monitor that answers DDC/CI and each setting it offers (JSON)
.\om3n-command.ps1 monitor -Display 2                                   # one monitor
.\om3n-command.ps1 monitor -Display 2 -Set responsetime -Value 4
.\om3n-command.ps1 monitor -Display 2 -Set adaptivesync -Value 1 -Simulate   # says what it would send, sends nothing
.\om3n-command.ps1 monitor -Display 2 -Dump > before.txt                  # every code as it stands, one line each; change a
                                                                         # setting on the monitor's joystick, dump again, diff
```

On any monitor: `brightness`, `contrast`, `sharpness`, `gainred`, `gaingreen`, `gainblue`, `colortemp` (where the
monitor offers presets), `blackstretch` (0 off, 1 low, 2 medium, 3 high, where the monitor lists it), and `input` shown
only. On an OMEN monitor also HP's own: `hpenhance`, `responsetime`
(1 to 5), `mprt` (0 off, 1 to 5), `adaptivesync`, `fpscounter`, `fpslocation` (0 top left, 1 top right, 2 bottom
left, 3 bottom right), `crosshair`; `crosshairstyle`, `picturemode`, `shadowvision` and `edgeprecision` are shown
only. A setting is refused when the monitor does not list its code. Changing `adaptivesync` blanks the screen for
a moment while the link is renegotiated. The monitor's Management menu must have DDC/CI on, and the command runs
in the desktop session because Windows enumerates monitors there.

## Games

```powershell
.\om3n-command.ps1 game arc                   # ARC Raiders: every copy found, each setting now, the tuned set, the FSR table, the last recorded session (JSON)
.\om3n-command.ps1 game arc -Action apply     # write the tuned set to every copy's file
.\om3n-command.ps1 game arc -Action revert    # write back the values the file had before the first apply
.\om3n-command.ps1 game bf6                   # Battlefield 6: the same, without the FSR table
```

Each game keeps its graphics settings in a text file (ARC Raiders under `%LOCALAPPDATA%`, Battlefield 6 under
`Documents`) and rewrites that file when it exits, so `apply` and `revert` refuse while it runs. The first `apply` keeps a copy of the file as it was in
`C:\ProgramData\SkYn3tLab\om3n-command-games\`; `revert` takes its values from that copy. Every write leaves a
dated `.bak-` copy beside the game's file. A setting is written only when it occurs exactly once in the file;
otherwise nothing is written and the command says so.

The tuned set, with what each setting does, is in `app\om3n-command-games.ps1`. Your own picks go in
`C:\ProgramData\SkYn3tLab\om3n-command-games\tuned-<game>.json` (for ARC Raiders `tuned-arc.json`, say
`{ "FSRMode": "Balanced" }`): each key named there replaces that tuned value, the rest stay, and a key the game
does not have is refused. ARC Raiders' quality groups follow Unreal
Engine's scale (0 Low, 1 Medium, 2 High, 3 Epic, 4 Cinematic); Battlefield 6's run from 0 to 3, and EA publishes
no table pairing those numbers with the menu's names. The settings the page marks (what you see far away) change
what is drawn at a distance; the rest cost frames without changing what is visible far away.
For ARC Raiders the Games page also shows, for the monitor's size, what the game renders in each FSR mode (AMD's factors per axis:
Native AA 1.0, Quality 1.5, Balanced 1.7, Performance 2.0, Ultra Performance 3.0) and what the card did in the
last recorded session of the game: a card that averaged four fifths of its typical board power at 85 percent load
or more was limited by power, and more frames then come only from a lighter FSR mode or a higher power limit.

ARC Raiders (`arc`) has one settings file for the Steam and Epic copies and another for the Xbox app copy; the
command finds whichever are present. Its Audio menu offers no quality level, so there is nothing to set there.

Battlefield 6 (`bf6`) keeps one profile per store: the EA app's copy reads `Documents\Battlefield 6\settings\PROFSAVEbf6mp_profile`
and Steam's reads the one in `settings\steam`. Only that profile is written; `PROFSAVEbf6mp` beside it is the
game's save and is never touched. An Epic Games Store copy is not covered yet, because where it keeps its profile
has not been read from an installed copy. `GstRender.AMDIntelAntiAliasing` is left alone: what its numbers mean
is published nowhere.

## Sensors and memory

```powershell
.\om3n-command.ps1 status          # temperatures, load, fan selection
.\om3n-command.ps1 sensors         # everything Windows offers: CPU power, per-thread load and frequency, GPU, drives, network
.\om3n-command.ps1 memory          # memory profile in use
.\om3n-command.ps1 memory 3200     # select a profile for the NEXT boot (a BIOS setting; needs a restart)
```

## What this machine cannot do

- **Custom fan curves, per-fan speed, pump speed.** The BIOS offers three modes and has no command for anything else.
- **Chassis fan and pump readings.** Nothing reports them, HWiNFO included.
- **Per-core temperatures, voltages, the SATA drive's temperature.** They need a kernel driver, which this tool does not have.
- **Network Booster.** HP's service refuses the call from outside Gaming Hub.
- **LEDs on the graphics card.** Not supported.

## Logs

Everything is in `C:\ProgramData\SkYn3tLab\` (the Activity page has **Open the log folder**). Each line is written
straight through to the disk, so the last lines survive a freeze.

| File | What is in it |
|---|---|
| `telemetry\telemetry-<date>.csv` | The black box: one line a second while the app runs, every reading the Home graph draws (it runs from sign-in, window open or not). Processor temperature, load, clock, power; graphics temperature, hotspot, memory temperature, load, clocks, voltage, power, fan, frames per second (the driver's count on the main display, 0 outside a game), the longest frame of that second in milliseconds (the stutter an average hides); memory; and which program was in front. Kept 14 days |
| `telemetry\crash-<time>.txt` | Written at the first start after the PC stopped without a clean shutdown: the blue-screen code (0 means a freeze, reset or power loss), the last three minutes of readings before it went down, the settings changed before it, the sign-in list, hardware-error records |
| `om3n-command-changes.log` | The settings journal: a `START` line before every change, then `END`, or `ERROR` if the command failed. A `START` with nothing after it means the PC went down during that change |
| `om3n-command-app.log` | The app: opened, closed, every command with its output, and every error with where it happened. An error in a control no longer closes the app; it is logged and shown on the status bar |
| `om3n-command-startup.log` | The last run of the sign-in list |
| `telemetry\blackbox-errors.log` | Why the recorder stopped, when it is run by hand outside the app (inside the app, errors go to `om3n-command-app.log`) |

```powershell
.\om3n-command.ps1 log            # is the black box recording, latest reading, crash reports
.\om3n-command.ps1 log show       # the last minute of readings
.\om3n-command.ps1 log crash      # the newest crash report
.\om3n-command.ps1 log changes    # the last 30 lines of the settings journal
.\om3n-command.ps1 log off        # stop recording ("log on" starts it again); the app obeys within seconds
```

The app in the notification area, recorder included, is one process of about 170 MB (measured). If you
Quit the app, recording stops until it is started again.

## Stopping OMEN Gaming Hub, HP's services and AMD Software from starting

Neither app is needed for anything above, and both can write the same settings. The switch "OMEN Gaming Hub and AMD
Software start with Windows" on Home does this (off runs `off -CloseNow`, on runs `on`). Or, from an administrator PowerShell:

```powershell
.\vendor-startup.ps1                  # show what is set and what is running
.\vendor-startup.ps1 off -CloseNow    # turn their sign-in starts off and end the running copies
.\vendor-startup.ps1 on               # put every start back
```

`off` disables Gaming Hub's startup task, its background tasks (Microsoft's "Let Windows apps run in the
background" policy, force-deny for the Gaming Hub package: without it Windows still starts Gaming Hub's background
process at every sign-in, and it sends its own lighting and fan setting) and its `OmenInstallMonitor` and
`OmenOverlay` tasks, and AMD Software's
`StartCN` and `StartDVR` tasks, and sets HP's six background services to Disabled (`HPOmenCap`, `HPAppHelperCap`,
`HPDiagsCap`, `HPNetworkCap`, `HPSysInfoCap`, `HpTouchpointAnalyticsService`). Nothing is uninstalled and the AMD
driver's services stay. What you give up: OMEN Gaming Hub altogether until you run `on`, and AMD Software's overlay,
hotkeys, recording and update notices. AMD Software still opens by hand and starts its background part until you
sign out.

Driver installs turn the starts back on: AMD's installer registers `StartCN` and `StartDVR` again, and Windows
Update's HP component update sets HP's services back to Automatic. So `off` also registers a guard task,
`SkYn3tLab-om3n-command-vendor-guard`, which runs as the system account when Windows starts, 30 seconds after AMD's
installer registers either task, and 30 seconds after Windows Update installs anything. It turns off any start that
came back and ends the copies that were running, writing one line for each time it acts to
`C:\ProgramData\SkYn3tLab\om3n-command-vendor-guard.log`. While everything stays off it does nothing, so AMD
Software opened by hand keeps running. `on` removes the guard. `.\vendor-startup.ps1 guard` registers it again (or
removes it) to match the current choice; the installer runs it.

## Lighting before you sign in

```powershell
.\lights-at-boot.ps1                  # show whether it is on, and the last run
.\lights-at-boot.ps1 on Om3n         # apply that saved look every time Windows starts
.\lights-at-boot.ps1 off
```

The same choice is on the Lighting page ("At the sign-in screen"). A scheduled task applies the look as the system account when Windows starts, so the lights are set at the sign-in
screen. It runs the installed `om3n-command.ps1`, which only an administrator can change. Its log is `C:\ProgramData\SkYn3tLab\om3n-command-lights-boot.log`.

## Install without the Setup

The zip on the release page holds the app with three scripts at its top. Unpack the whole zip, then run them in
PowerShell as administrator from inside the unpacked folder (`-ExecutionPolicy Bypass` lets PowerShell run them).

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1      # install, or update over an earlier version
```

It copies the app to `C:\Program Files\Om3n Command`, builds `Om3n Command.exe`, creates the default lighting look if
you have none, registers the two tasks that start the app, puts the shortcuts on your desktop and in the Start menu and starts the app.
Updating replaces the files and removes those the new version no longer has; your saved looks, sign-in list, logs
and recorded readings are never overwritten. The unpacked folder can be deleted afterwards.

```powershell
powershell -ExecutionPolicy Bypass -File "C:\Program Files\Om3n Command\repair.ps1"
```

When the app no longer starts or a shortcut does nothing: it registers every task again, rewrites the shortcuts,
checks every installed file and restarts the app. If a file
itself is damaged (the check names it), run `repair.ps1` from a freshly unpacked zip instead, which also replaces
every installed file.

```powershell
powershell -ExecutionPolicy Bypass -File "C:\Program Files\Om3n Command\uninstall.ps1"
```

It ends the app, lets OMEN Gaming Hub, HP's services and AMD Software start with Windows again if the app had stopped
them (`-KeepVendorOff` leaves them as they are), removes the tasks, the shortcuts and the Settings > Apps entry, and
deletes `C:\Program Files\Om3n Command`. Your settings, logs and recorded readings stay in `C:\ProgramData\SkYn3tLab`
for a later install; `-RemoveData` deletes them too.
