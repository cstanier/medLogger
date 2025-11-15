# MedLogger

A Garmin Connect IQ widget for logging medication intake on Garmin Venu 3S.

## Overview

MedLogger is a widget application designed to help users track their medication intake directly from their Garmin watch. It provides quick and easy logging with offline support and automatic sync to a backend service.

## Features

- **Quick Log**: One-tap logging of medications
- **Glance View**: At-a-glance view of last medication and sync status
- **Offline-First**: Log medications without phone connection
- **Automatic Sync**: Syncs to backend when connection is available
- **Customizable**: Configure medications via Garmin Connect settings

## Target Device

- Garmin Venu 3S
- API Level: 5.2.0 or higher

## Project Structure

```
medLogger/
├── manifest.xml         # App manifest
├── monkey.jungle        # Build configuration
├── resources/           # Resources (layouts, strings, drawables)
│   └── strings/
│       └── strings.xml
└── source/             # Source code
    ├── medLoggerApp.mc    # Main application
    └── medLoggerView.mc   # Main view
```

## Development

This project is built using the Garmin Connect IQ SDK.

### Requirements

- Garmin Connect IQ SDK
- Visual Studio Code with Monkey C extension (recommended)
- Garmin device or simulator

### Building

1. Open the project in Visual Studio Code
2. Use "Monkey C: Build for Device" command
3. Deploy to device or simulator

## Design Documentation

For detailed architecture and implementation details, see the design documentation in the `docs/` folder (not included in this repository).

## License

MIT License

## Author

Built with Claude Code
