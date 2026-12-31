# osHeat

> My hands are FREEZING! A frigid MacBook kills your vibe.
> osHeat: the intelligent utility that warms your laptop's chassis.

osHeat is the thermal comfort utility for MacBook. A laptop that sat in a cold
car or a drafty room has ice-cold aluminum, so the palm rests are unusable and
your productivity is over. Instead of waiting for the chassis to warm up on
its own, osHeat loads the CPU on purpose, so the processor warms the chassis.
Your palm rests and keyboard reach a comfortable temperature in minutes.

osHeat is for developers, students, and professionals who do not let the cold
decide when they work.

## Key features

- Rapid comfort: osHeat puts a controlled load on the CPU, so the machine
  goes from "frozen" to "ready to work". You select from 25% to 100% of the
  cores and a duration from 30 seconds to 5 minutes.
- Smart thermal regulation: osHeat reads the macOS thermal state
  (`ProcessInfo.thermalState`). It does not start a run unless the state is
  `nominal`. If the state reaches `fair` or `serious` during a run, osHeat
  stops the load immediately. You cannot bypass this. macOS and osHeat
  together decide when the heating stops.
- Live feedback: the main window shows a usage gauge for each core. The menu
  bar panel offers the same controls and counts down the remaining time. You
  turn it on with `Enable Menu Bar Control Panel` in the main window.

## Honest expectations

- The fans spin up. That is macOS protecting the machine, and osHeat stops
  the load when macOS reports a warm state.
- Aluminum holds its temperature, so the chassis needs minutes, not seconds.
- Heating drains the battery. Run long sessions on mains power.
- osHeat requires macOS 14.0 or later on Apple Silicon.

osHeat is also an honest CPU load tool. You choose how many hardware cores to
run and for how long, and the main window shows the usage of every core while
the load runs.

## Usage

1. Select a duration: 30 seconds, 1 minute, 2 minutes, or 5 minutes.
2. Select a target CPU load: 25%, 50%, 75%, or 100%. osHeat converts the
   percentage into a core count for your machine.
3. Press `Start Heating`. The gauges show the usage of each core once per
   second, and the status pill shows the thermal state.

The menu bar panel offers the same controls. Turn it on with
`Enable Menu Bar Control Panel` in the main window. During a run the panel
counts down the remaining time. If the thermal state leaves `nominal`, osHeat
stops the load and the status turns orange or red.

## Source files

- `main.swift` contains the app: the main window, the optional menu bar panel,
  the thermal state polling, and the start and stop logic for the load.
- `Heater.swift` contains the load. `Heater.shared` starts one thread per core,
  and each thread runs until `stop()` signals it. A timer calls `stop()` when
  the duration ends.
- `cpuUsageMonitor.swift` contains the per-core gauges. It reads core counters
  from `host_processor_info` (`PROCESSOR_CPU_LOAD_INFO`) once per second and
  compares each reading with the previous one. The sampler pauses while the
  window and the panel are hidden.
- `Info.plist` and `osHeat.entitlements` hold the bundle configuration for the
  sandboxed Mac App Store build.

## Version

`VERSION` holds the version, and `CFBundleShortVersionString` in `Info.plist`
must match it. Each release carries the tag `v<version>`.

## Release

Run `publish/osHeat.sh` from the repository root. The script publishes the
public source snapshot at `apps/osHeat/_dist` to the standalone osHeat
repository and pushes the `v<version>` tag. Then it creates a release for
that tag on the forge that hosts the remote (Gitea or GitHub) and attaches
the signed installer that bazel builds from `//apps/osHeat:pkg` with
`--config=distribution`. That build needs the Developer ID keys in the
keychain. The script also notarizes the package with Apple and staples the
ticket, so downloads from the release page open without a Gatekeeper
warning. The profile comes from the keychain and defaults to `osHeat`;
override it with `NOTARY_PROFILE`, or set it empty to publish an
un-notarized package on purpose. An un-notarized package is uploaded with a
warning, and macOS blocks it after download.
`--dry-run` previews the whole run, and `--no-release` publishes
the source without touching the release. The App Store upload is a separate
path: `apps/osHeat/scripts/publish.sh` builds `//apps/osHeat:pkg` with
`--config=appstore` and uploads it with `xcrun altool`.

## App Store listing

The current metadata submitted to App Store Connect. Keep this section in
sync with the store listing on each release.

### Promotional text

My hands are FREEZING! A frigid MacBook kills your vibe. Introducing osHeat:
the intelligent utility that warms your laptop's chassis.

### Description

The thermal comfort utility for MacBook.

We've all been there: you open your laptop after a night in a cold car, and
the ice-cold aluminum makes it impossible to focus. Instead of waiting for
the chassis to warm up, osHeat turns your processor into a radiator, on
purpose, and brings your palm rests and keyboard back to a comfortable
temperature in minutes.

Built for developers, students, and professionals who refuse to let the
elements dictate their productivity.

Key Features:
- Rapid Comfort: go from "frozen" to "ready to work" with a controlled CPU
  load.
- Smart Thermal Regulation: osHeat only heats when macOS reports a nominal
  thermal state, and stops the instant the system says it is warm enough.
  There is no way to bypass it.

Heads up: the fans will spin up, and heating drains the battery, so use
mains power for long sessions. osHeat is meant for cold environments, to
bring a cold machine back to normal. Requires macOS 14 or later on Apple
Silicon.

### Keywords

laptop heater, cold hands, cpu warmer, thermal test, frigid weather

## License

MIT. See [LICENSE](LICENSE).
