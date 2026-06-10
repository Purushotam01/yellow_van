# Yellowvan Fleet Telemetry - Flutter Client-Side Engine

A high-performance, battery-optimized Flutter prototype acting as a real-time data engine. It consumes a structured binary telemetry stream, decodes packets concurrently using Dart Isolates, and renders smooth vehicle movement alongside a live matrix video simulation at a consistent 60 FPS.

---

## Architectural Overview (MVVM)

The codebase strictly enforces clean architecture boundaries:
1. **Domain Layer (`lib/domain/models/`)**: Defines the data blueprint (`TelemetryModel`) and contains zero-copy parsing logic.
2. **Data Layer (`lib/data/`)**: 
   - `TelemetryRepository` handles ingestion from the active WebSocket endpoint (`ws://13.200.215.102/anon-api/ws/fleet-stream`) and handles automatic failover to the HTTP endpoint (`http://13.200.215.102/anon-api/test/task/random-map-data`) upon disconnection.
   - `TelemetryDecoderIsolate` spawns and manages a background Isolate for off-thread parsing.
3. **Presentation Layer (`lib/presentation/`)**:
   - `TelemetryViewModel` exposes UI-consumable data streams, manages connection states, and logs location history.
   - Scoped widgets handle localized painting and animation tickers.

---

## Technical Implementations & Optimizations

### 1. High-Performance Zero-Copy Memory Slicing (Task 2)
To prevent heap allocation bloat and minimize Garbage Collection (GC) pauses, we avoid allocating intermediate lists or duplicating arrays. 

Using **`ByteData.sublistView()`**, we read directly from the underlying buffer:
```dart
// Zero-copy view representation
final byteData = ByteData.sublistView(buffer);

// Precise offset reading using Float64 representation
final double lat = byteData.getFloat64(0, Endian.big);
final double lng = byteData.getFloat64(8, Endian.big);

// Slicing the remaining 48-bytes chunk as a view of the original memory buffer
final Uint8List chunk = Uint8List.sublistView(buffer, 16, 64);
```

### 2. Concurrent Background Decoders via Dart Isolates (Task 1)
To prevent main thread jank, all parsing calculations are offloaded to a long-lived Dart Isolate:
- We establish a persistent bidirectional channel (`ReceivePort` / `SendPort`).
- Raw binary chunks are sent straight to the background worker.
- The background thread utilizes zero-copy slicing to peel off variables, transmitting a lightweight representation back to the main thread.
- Fully handled inside [telemetry_decoder_isolate.dart](file:///Users/purushotamkumar/Downloads/yellow%20van/lib/data/services/telemetry_decoder_isolate.dart).

### 3. Smooth UI Interpolation & Rebuild Isolation (Task 3)
- **Linear Interpolation (Lerp)**: An `AnimationController` and `Tween<LatLng>` translate the marker from Point A to Point B over the 1-second pulse duration. If a new coordinate arrives before the previous transition is completed, the animation restarts from its current interpolated coordinate to prevent teleportation/jumping.
- **Rebuild Isolation**: We do not invoke global state rebuilds. By placing an `AnimatedBuilder` directly inside a localized `MarkerLayer` via a scoped stream, we repaint only the marker when the coordinate shifts, keeping the rest of the map and dashboard layout static.

### 4. Client-Side CustomPaint Matrix Renderer (Task 4)
- **Grid Painting**: Extracted 48-byte chunks are visualized as an 8x6 grid of glowing cells. Colors are computed dynamically using `HSLColor` based on the byte's intensity, creating a responsive Matrix-style green radar/video.
- **Repaint Isolation**: The canvas is wrapped in a **`RepaintBoundary`**. This forces the compositor to cache the layer, preventing high-frequency pixel repaints on the matrix from invalidating the rest of the application dashboard.

---

## Memory Lifecycle Safety

To satisfy battery-efficiency and zero-memory leak guidelines:
- **Streams**: All `StreamSubscriptions` (WebSocket listeners, Isolate listeners, coordinates listeners) are fully cancelled on widget disposal.
- **Isolates**: The long-lived isolate's `ReceivePort` is closed and the isolate itself is killed (`_isolate?.kill()`).
- **Controllers**: The map controller and animation controllers are explicitly disposed.

---

## Getting Started

### Prerequisites
- Flutter SDK (>=3.11.5)
- Android / iOS / Web simulator

### Installation & Run
1. Fetch dependencies:
   ```bash
   flutter pub get
   ```
2. Run unit tests to verify slicing correctness:
   ```bash
   flutter test
   ```
3. Run the project:
   ```bash
   flutter run
   ```
