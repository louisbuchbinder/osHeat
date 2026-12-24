# osHeat

osHeat loads the CPU of a Mac so you can test its thermal behavior.

You choose how many hardware cores to run and for how long. The main window
shows the usage of every core while the load runs. osHeat also reads the macOS
thermal state (`ProcessInfo.thermalState`). When macOS reports `fair` or
`serious`, osHeat stops the load and refuses to start a new one.

## Requirements

macOS 14.0 or later on Apple Silicon.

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

## License

MIT. See [LICENSE](LICENSE).
