# macOS Client

This folder now contains:
- `BroTrainerCore` Swift package target with shared rule engine and API client.
- `BroTrainerAppSupport` target with testable macOS app coordination logic.
- `BroTrainerApp` executable target (menu bar app + fullscreen intervention overlay).

## Run tests
```bash
cd macos
swift test
```

## Run app
```bash
cd macos
swift run BroTrainerApp
```

Optional env override:
```bash
BRO_TRAINER_API_BASE_URL=http://127.0.0.1:18080 swift run BroTrainerApp
```
