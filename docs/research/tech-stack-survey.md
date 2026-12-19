# Tech Stack & Language Survey: Offline 2D Basketball Manager

> **Scope:** macOS desktop-first, offline single-player, data-heavy 2D sports management simulator, with a cross-platform path to iOS/Android later.
> **Decision status:** Research input only. This survey does **not** pick the final stack—that decision belongs to the human grilling ticket.

---

## 1. Executive Summary

A basketball franchise manager is architecturally **80–90% data application** (rosters, contracts, draft boards, cap sheets, sortable/filterable stat tables, news feeds, forms, drag-and-drop rotations) and **10–20% 2D canvas** (live court visualization, shot charts, spray maps, player movement dots).

Primary-source precedents and framework documentation consistently point to a single structural truth:

- **Simulation speed is rarely the bottleneck on day one.** Even Basketball GM (ZenGM)—running 100% client-side in TypeScript inside a browser Web Worker—demonstrated that **database I/O and serialization** (not raw CPU math) dominated multi-decade season latency ([ZenGM Blog — DB Normalization](https://basketball-gm.com/blog/)).
- **UI density, typography, and virtualized tables are the real bottleneck.** Commercial sports sims spend enormous engineering time on UI. Sports Interactive explicitly cited UI/UX and legacy engine maintenance costs when migrating *Football Manager* from its custom C++ engine to Unity—a rewrite difficult enough that *FM25* was delayed and then cancelled outright in February 2025 ([Football Manager — FM25 Development Update](https://www.footballmanager.com/news/development-update-football-manager-25)).
- **Raw C/C++/Rust is technically possible**, especially if paired with a high-productivity UI layer (FFI core + thin UI). Building the *entire* app UI in C with SDL3/raylib/Clay/Dear ImGui works best if the goal is learning low-level graphics and shipping a minimalist/utilitarian look—not if the goal is fast solo iteration toward a crisp, editorial sports-sim UI on both macOS and mobile.

---

## 2. Real-World Sports Management Precedents

| Game / Franchise | Verified Tech & Architecture | Key Lesson for This Project |
| :--- | :--- | :--- |
| **Basketball GM / ZenGM** | **TypeScript + React + Bootstrap**, 100% client-side offline SPA, **IndexedDB** storage with custom cache layer, simulation isolated in a **Shared Worker / Web Worker** ([zengm-games/zengm](https://github.com/zengm-games/zengm)). | Proves a pure TypeScript single-dev basketball manager can simulate decades of history cleanly and fast. Also shows the main lesson: normalization and persistence design beat language speed (see [ZenGM Blog](https://basketball-gm.com/blog/)). |
| **Football Manager** (Sports Interactive) | Historically a proprietary **C++ legacy engine**; migrated to **Unity** for the next era. *FM25* was cancelled on Feb 6, 2025 citing UI/UX and quality bars not yet met during the transition ([FM25 Cancellation Update](https://www.footballmanager.com/news/development-update-football-manager-25); [GamesIndustry.biz interview](https://www.gamesindustry.biz/)). | Even a large studio with decades of C++ sim code hit severe maintenance and UI ceilings, and even with Unity, rebuilding data-heavy management UI is the hardest part of the project. |
| **Out of the Park Baseball (OOTP)** | Built in **C++** under creator/lead developer Markus Heinsohn ([OOTP Developments](https://www.ootpdevelopments.com/)). *(Note: exact internal UI toolkit is not publicly documented in an official engineering spec.)* | Demonstrates that C++ can power a deep, long-lived commercial sports sim, though built over 20+ years of dedicated iteration rather than a solo greenfield timeline. |

---

## 3. Category-by-Category Evaluation

### 3.1 Dedicated Game Engines

#### Godot 4 (GDScript vs. C#/.NET)
- **License & platforms:** Fully open-source **MIT License** ([godotengine/godot `LICENSE.txt`](https://github.com/godotengine/godot/blob/master/LICENSE.txt)). Exports to macOS, iOS, and Android.
- **GDScript vs. C# caveats:**
  - GDScript has first-class export support across desktop, mobile, and web, and fast editor iteration, but lacks static-typing ergonomics/ecosystem depth compared to C#/TypeScript/Rust for complex domain modeling.
  - **C# (.NET) mobile export caveats:** Official Godot 4 docs mark both **Android and iOS C# export as experimental**. Android C# currently supports 64-bit architectures only (no `arm32`/`x86`); iOS C# requires macOS + Xcode, and official simulator templates support `x64` only; C# web export is unsupported in Godot 4 ([Godot Docs — C# Basics](https://docs.godotengine.org/en/stable/tutorials/scripting/c_sharp/c_sharp_basics.html); [Godot Docs — Exporting for iOS](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_ios.html)).
- **Data tables & UI:** Godot provides `Control` nodes such as `Tree` (multi-column hierarchical rows with `TreeItem` objects) and `ItemList` (flat lists), **not** a native virtualized spreadsheet-grade DataTable with built-in multi-column sorting, pinning, filtering, and rich cell templates ([Godot Docs — Tree](https://docs.godotengine.org/en/stable/classes/class_tree.html); [Godot Docs — ItemList](https://docs.godotengine.org/en/stable/classes/class_itemlist.html)). Building polished editorial layouts in Godot themes takes manual effort.
- **2D canvas & persistence:** Excellent 2D court/animation tools (`CanvasItem`, `Node2D`, shaders, tweens). SQLite is cleanly available via the MIT-licensed GDExtension **`godot-sqlite`** supporting macOS Universal, Android (`arm64`/`x86_64`), and iOS (`arm64`), though mobile builds must copy read-write databases into `user://` ([2shady4u/godot-sqlite](https://github.com/2shady4u/godot-sqlite)).

#### Unity (Unity 6 + C# + UI Toolkit)
- **License:** **Unity Personal** is free below **$200,000 USD** trailing 12-month revenue/funding, and starting with **Unity 6**, the "Made with Unity" splash screen is **optional** ([Unity Personal / Licensing](https://unity.com/products/unity-personal)). Proprietary closed-source runtime with past licensing-trust volatility (worth noting, even under current favorable indie terms).
- **Data tables & UI:** **UI Toolkit** uses Flexbox-like layout (USS/UXML) and includes **`MultiColumnListView`**, a genuinely **virtualized** multi-column table control (`makeCell` / `bindCell` recycling with `FixedHeight` or `DynamicHeight`) ([Unity Docs — MultiColumnListView](https://docs.unity3d.com/ScriptReference/UIElements.MultiColumnListView.html)). Far stronger for data grids than Godot out of the box, though still heavier/less ergonomic than HTML+CSS/TanStack or Flutter `TableView` for rapid editorial iteration.
- **2D canvas & mobile:** Mature macOS, iOS, and Android export pipeline. Strong 2D rendering and animation ecosystem. SQLite requires third-party plugins or NuGet/managed wrappers (care needed with IL2CPP/AOT stripping on iOS).
- **Fit caveat:** Heavy editor/build footprint for a primarily 2D data-driven sim, and steep learning curve for a backend engineer new to game engines.

---

### 3.2 Low-Level Native Stacks

#### C (SDL3 / raylib / Clay / Dear ImGui via `cimgui` / `dear_bindings` + SQLite)
- **Windowing & rendering:**
  - **SDL3** has mature, first-class docs for **macOS** (CMake/Universal Binary), **iOS** (`SDL3.xcframework`, inline `SDL_main`), and **Android** (`SDLActivity.java` shim + Python bootstrap script; API 21+, NDK r28c+) ([README-platforms](https://github.com/libsdl-org/SDL/blob/main/docs/README-platforms.md); [README-macos](https://github.com/libsdl-org/SDL/blob/main/docs/README-macos.md); [README-ios](https://github.com/libsdl-org/SDL/blob/main/docs/README-ios.md); [README-android](https://github.com/libsdl-org/SDL/blob/main/docs/README-android.md)).
  - **raylib** gives a very clean C API for macOS and Android (binary releases and Wiki guides), while **iOS** is not a primary official target and relies on community ports/custom setups ([raylib GitHub](https://github.com/raysan5/raylib); [raylib Wiki](https://github.com/raysan5/raylib/wiki)).
- **UI & layout libraries:**
  - **Clay** (`nicbarker/clay`) is a zero-dependency, single-header C flexbox-like layout library using static arena allocation (~3.5MB for 8,192 elements), microsecond layout, and ~15KB Wasm output ([nicbarker/clay](https://github.com/nicbarker/clay)). *Crucial limit:* Clay outputs primitive render commands only—**you still own font loading, text shaping, scrolling widgets, inputs, drag-and-drop, table sorting/filtering, accessibility, and styling.**
  - **Dear ImGui** (C++) includes a strong **Tables API** (scrolling, sorting, resizing, clipping). C consumers must use **`cimgui`** or the official **`dear_bindings`** generator (`dcimgui.h`/`dcimgui.cpp`) ([ocornut/imgui](https://github.com/ocornut/imgui); [dearimgui/dear_bindings](https://github.com/dearimgui/dear_bindings)). *Crucial limit:* Dear ImGui's own README explicitly states it is designed for **programmer tools, debuggers, and content-creation UIs**, not stylized end-user interfaces—achieving a crisp editorial sports-sim aesthetic fights its design grain.
- **Text shaping & HiDPI:** Full internationalized typography, kerning, ligatures, fallback fonts, and crisp Retina/HiDPI text require integrating **HarfBuzz** (shaping) + **FreeType** (rasterization) or platform text APIs (CoreText) manually ([HarfBuzz docs](https://harfbuzz.github.io/)).
- **Persistence:** **SQLite** is public-domain and distributed as a single-file C amalgamation (`sqlite3.c` + `sqlite3.h`), making it trivial to embed with zero external dependencies ([SQLite Amalgamation](https://www.sqlite.org/amalgamation.html); [SQLite Copyright](https://www.sqlite.org/copyright.html)).

#### C++ (Custom Engine or Qt)
- **Custom C++ + Dear ImGui/SDL3:** Shares most of the C pros/cons above, adding RAII/containers/richer libraries at the cost of higher language complexity and slower compile times. Proven at commercial scale (OOTP, legacy Football Manager), though modern teams increasingly hesitate to maintain custom UI stacks.
- **Qt (`QTableView` / QML):** `QTableView` + `QAbstractTableModel` is one of the strongest native desktop data-grid toolkits available. **Major mobile licensing caveat:** Static linking (commonly required or strongly favored on iOS, plus signed app-bundle constraints on iOS/Android) conflicts with **LGPLv3's** requirement that users be able to relink against modified Qt libraries. Closed-source mobile distribution practically requires either careful compliance engineering (providing object files/relinking scripts, still contested on iOS) or purchasing a **commercial Qt license** ([Qt Licensing](https://www.qt.io/qt-licensing)).

#### Rust (Bevy / egui / iced)
- **Bevy (`bevy_ui`):** ECS-driven engine with Flexbox layout (Taffy backend). iOS support is relatively solid; Android works via `cargo-apk`/NDK with rougher edges. However, `bevy_ui` is still young for dense data-table/form apps—no turnkey spreadsheet/DataTable widget ([Bevy](https://bevy.org/)).
- **egui (`eframe` + `egui_extras::TableBuilder`):** Immediate-mode Rust UI with a capable `TableBuilder` (striped, resizable columns, header/body scroll) and cross-platform support (desktop, Web, Android, iOS setups) ([emilk/egui](https://github.com/emilk/egui); [egui_extras `TableBuilder`](https://docs.rs/egui_extras/)). Like Dear ImGui, looks utilitarian by default; touch ergonomics (column resizing, small row heights) need extra care on mobile.
- **iced:** Elm-architecture retained-mode Rust GUI with a native `table` widget. Primarily targets desktop (macOS/Windows/Linux) and Web/WASM; **first-party mobile (iOS/Android) support is limited/experimental**, relying on community wrappers ([iced-rs/iced](https://github.com/iced-rs/iced)).
- **Where Rust shines brightest:** As a **core simulation library** (memory safety, zero GC, strong type system, easy FFI/WASM), rather than forcing it to be the UI layer.

---

### 3.3 Hybrid UI + 2D Canvas App Stacks

#### Flutter (Dart + Impeller + `CustomPainter` + `TableView`)
- **Cross-platform:** First-class, stable single-codebase support across **macOS, iOS, and Android** (plus Windows/Linux/Web).
- **Rendering & 2D canvas:** **Impeller** uses Metal on Apple platforms with precompiled shaders to eliminate runtime shader jank on iOS/macOS (and Android). **`CustomPainter` + `Canvas`** gives crisp, HiDPI-aware, 60/120 FPS hardware-accelerated 2D drawing for basketball courts, shot charts, passing lanes, and live possession animations ([Flutter — Impeller](https://docs.flutter.dev/perf/impeller); [Flutter — `CustomPainter`](https://api.flutter.dev/flutter/widgets/CustomPainter-class.html)).
- **Data tables:** The official **`two_dimensional_scrollables`** package provides **`TableView`**, a **lazily rendered 2D virtualized table** supporting bidirectional/diagonal scrolling, pinned/sticky rows and columns, cell merging, and custom styling ([`two_dimensional_scrollables` on pub.dev](https://pub.dev/packages/two_dimensional_scrollables); [Flutter — Two-dimensional scrolling](https://docs.flutter.dev/)).
- **Visual polish ceiling:** Very high. Full custom design system control (typography, spacing, color tokens, animations, editorial print-like layouts) without looking like default web boilerplate or dev tooling.
- **Persistence & FFI:** **`drift`** (type-safe reactive SQLite, `.watch()` streams, background isolate execution) + `drift_flutter` + `sqlite3_flutter_libs` works identically across macOS, iOS, and Android ([Drift docs](https://drift.simonbinder.eu/)). Direct C interop via **`dart:ffi`**, and seamless Rust interop via **`flutter_rust_bridge`** (Flutter Favorite, supports sync/async/streams across macOS/iOS/Android/Web) ([fzyzcjy/flutter_rust_bridge](https://github.com/fzyzcjy/flutter_rust_bridge); [docs](https://cjycode.com/flutter_rust_bridge/)).
- **Trade-offs:** Requires learning Dart (small jump from backend languages). Desktop macOS ergonomics are mature, though web/CSS still has more off-the-shelf data-grid plugins than Flutter.

#### Tauri v2 + Web Stack (React / Svelte / Solid + TypeScript + Canvas2D/SVG)
- **Cross-platform:** Tauri v2 supports **macOS, Windows, Linux, iOS, and Android** using the **native OS WebView**—`WKWebView` on macOS/iOS and `Android WebView` on Android—keeping binaries tiny compared to Electron ([Tauri v2 Architecture](https://v2.tauri.app/concept/architecture/)). Mobile plugins can drop into Swift/Kotlin if ever needed ([Tauri v2 Mobile Plugins](https://v2.tauri.app/)).
- **Data tables & UI:** Unmatched ecosystem. **TanStack Table** (headless sorting, filtering, grouping, pagination) paired with **TanStack Virtual** (60 FPS row virtualization for 50,000+ rows) works across **React, Solid, and Svelte**, with 100% markup/CSS control ([TanStack Table](https://tanstack.com/table); [TanStack Virtual](https://tanstack.com/virtual)). Forms, drag-and-drop, keyboard shortcuts, typography (tabular numerals via `font-variant-numeric: tabular-nums`), charts, and responsive layouts are all solved problems.
- **2D canvas:** HTML5 **Canvas2D**, **SVG**, or lightweight WebGL covers 2D live courts, shot charts, and spray graphs effortlessly.
- **Persistence:** Official **`tauri-plugin-sql`** supports **SQLite** across macOS, Windows, Linux, iOS, and Android via `sqlx` ([Tauri v2 SQL Plugin](https://v2.tauri.app/plugin/sql/)), or you can use `rusqlite` directly in the Rust backend.
- **Visual polish ceiling:** Extremely high for editorial sports-sim UI—*if* intentionally designed (avoiding default Bootstrap/Tailwind-template "AI slop" requires deliberate typography, layout, and design direction, not a different runtime).
- **Trade-offs:** Subtle rendering differences between `WKWebView` (macOS/iOS) and Chromium-based `Android WebView`; mobile lifecycle and touch UX still require responsive CSS/layouts (desktop-first tables don't shrink onto phones automatically); IPC boundary between JS/TS frontend and Rust backend adds minor architecture overhead (mitigated by Tauri v2's custom-protocol IPC).

---

### 3.4 Hybrid Architecture: Pure Simulation Core + Thin UI

Instead of choosing one language for everything, a **pure simulation core** (no UI dependencies, deterministic RNG, pure state transitions) can be compiled to:
- **Rust core** → `flutter_rust_bridge` (for Flutter), direct crate linkage (for Tauri v2's Rust backend), **`cbindgen`** C headers (for Godot GDExtension / Unity / Swift / C), **`uniffi-rs`** (for Swift/Kotlin), or **`wasm-bindgen`** (for Web/browser builds) ([flutter_rust_bridge](https://github.com/fzyzcjy/flutter_rust_bridge); [mozilla/cbindgen](https://github.com/mozilla/cbindgen); [mozilla/uniffi-rs](https://github.com/mozilla/uniffi-rs); [wasm-bindgen](https://github.com/wasm-bindgen/wasm-bindgen)).
- **C core** → `dart:ffi` (Flutter), direct native plugin (Godot/Unity), or Emscripten WASM (web).

| Pattern | Pros | Cons |
| :--- | :--- | :--- |
| **Unified single-language** (e.g., all TS in Tauri/web, all Dart in Flutter, all GDScript/C# in Godot/Unity) | Fastest solo-dev iteration; zero FFI/serialization glue; single debugger & build pipeline; easiest early prototyping. | Slightly lower peak CPU throughput than native C/Rust (usually irrelevant until huge multi-league or Monte Carlo batch sims). |
| **Pure C/Rust core + thin UI** | Ultra-fast deterministic sim; cleanly unit-testable headless engine; portable across *any* future UI (macOS, iOS, Android, CLI, web); enforces strict domain/UI separation. | Two languages, two build toolchains, FFI boundary boilerplate, harder cross-boundary debugging, mobile cross-compilation setup (`.xcframework` / NDK). |

> **Practical note:** If you want pure domain/UI separation *without* paying the FFI tax on day one, both **Dart** (background `Isolate`) and **TypeScript** (Web Worker, as ZenGM does) allow keeping the simulation engine 100% pure and headless in the same language—with an escape hatch to swap in a Rust/C core later only if profiling justifies it. Tauri v2 is uniquely convenient here because **its backend is already Rust**, so starting with a Rust sim core requires **no extra FFI toolchain**—just Tauri commands.

---

## 4. Direct Answer: "Can We Build This in C (or C++/Rust)?"

**Short answer: Yes—you *can*.** Nothing stops a solo engineer from building an offline basketball manager in C, C++, or Rust. The real question is **where low-level control actually pays off vs. where it slows you down to a crawl**.

### Where C / C++ / Rust Genuinely Helps
1. **Batch simulation speed:** Simulating 1,230 regular-season games × 100 possessions (~123,000 possessions/season) or running 10,000 Monte Carlo projections takes **single-digit milliseconds** in C/Rust with flat, cache-friendly structs (`struct Player[]` / SoA arrays).
2. **Deterministic math & reproducibility:** Explicit integer/IEEE-754 floating-point control, explicit PRNG state, and zero GC pauses make seeded replay and regression testing rock-solid.
3. **Memory layout & footprint:** Tiny binaries, predictable arena/stack allocation, zero runtime bloat.
4. **Long-term portability:** Pure C (with zero deps) or Rust compiles to literally everything—macOS, iOS, Android, Linux, Windows, CLI tools, and WASM.
5. **Direct SQLite integration:** SQLite *is* C (`sqlite3.c`). Calling it directly from C/C++/Rust has zero wrapper friction.

### Where C / C++ / Rust Becomes a Real Solo-Dev Bottleneck (Especially New to Game Dev)
1. **Data tables:** A sports manager needs dozens of multi-column sortable, filterable, sticky-header, clickable, virtualized tables (rosters, contracts, draft prospects, league leaders, box scores, cap sheets, trade machine). With Clay/raylib/SDL3 you build all of that from scratch; even with Dear ImGui/egui you get a developer-tool aesthetic unless you invest heavily in custom drawing.
2. **Typography, text shaping & HiDPI on macOS:** Getting razor-sharp Retina rendering, tabular numbers (`tnum`), font weights, kerning, ellipsis truncation, wrapping, and international player names (e.g., Jokić, Dončić, Wembanyama, Antetokounmpo) requires wiring FreeType + HarfBuzz (or CoreText) yourself ([HarfBuzz docs](https://harfbuzz.github.io/)). Web/Flutter/Qt give you this on day one.
3. **Responsive layout, forms & drag-and-drop:** Depth-chart drag-and-drop, trade-machine sliders, search/filter bars, tooltips, modal dialogs, undo stacks, keyboard navigation, and later *reflowing* dense desktop layouts onto phone screens are massive time sinks in raw C.
4. **Visual polish ceiling ("editorial sports-sim" feel):** Crisp micro-borders, subtle surface hierarchy, custom badges/jersey icons, smooth transitions, and clean typographic rhythm are orders of magnitude faster to iterate in CSS/HTML or Flutter widgets than recompiling layout coordinates in C.
5. **Build, debug & mobile packaging overhead:** CMake + Xcode `.xcframework` + Android NDK/Gradle JNI shims + manual memory/sanitizer debugging (`ASan`/`UBSan`) steal energy from basketball simulation design, cap rules, and fun gameplay.

### Honest Rule of Thumb for C/C++/Rust
- **Choose full C/C++/Rust** if *building a minimalist, low-level engine from scratch is itself part of the goal/joy*—and you accept a simpler, more utilitarian UI (or a much longer timeline).
- **Choose a C/Rust *core* + Flutter/Tauri UI** if you want the engineering benefits (speed, determinism, zero GC, strict separation) *without* spending 70% of your solo hours reinventing text rendering and sortable tables.
- **Note on speed reality check:** For a single-player sim advancing one day or one season at a time, modern JS/TS (V8/JavaScriptCore) and Dart AOT already simulate 1,230 games in fractions of a second when data structures are kept in memory and DB writes are batched/normalized. Raw CPU speed usually matters *less* than SQLite schema design and UI responsiveness.

---

## 5. Side-by-Side Comparison Matrix

| Stack | Lang | Data Tables (Sort/Filter/Virt.) | 2D Court Canvas | Visual Polish Ceiling (Editorial UI) | Solo Backend-Dev Speed | Persistence (SQLite/JSON) | macOS-First | iOS/Android Later | License / Cost |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Tauri v2 + Web** (React/Svelte/Solid) | TS + Rust (thin or deep) | **Excellent** (TanStack Table + Virtual) | **Very Good** (Canvas2D / SVG) | **Very High** (requires design discipline) | **Very High** | **Excellent** (`tauri-plugin-sql` / `rusqlite`) | **Strong** (`WKWebView`) | **Good** (Tauri v2 mobile; CSS reflow + WebView quirks) | MIT / Apache-2.0 |
| **Flutter** | Dart (+ opt. Rust/C) | **Good–Very Good** (`TableView` virtualized) | **Excellent** (`CustomPainter` + Impeller) | **Very High** (custom design system) | **High** | **Excellent** (`drift` + `sqlite3` isolates) | **Strong** (native Metal/Impeller) | **Best-in-Class** (single codebase) | BSD-3-Clause |
| **Godot 4** | GDScript or C# | **Weak** (`Tree`/`ItemList`, manual table UX) | **Excellent** (full 2D engine) | **Moderate** (takes effort to feel editorial) | **Moderate** (GDScript fast; engine learning curve) | **Good** (`godot-sqlite` GDExtension) | **Strong** | **Good** (GDScript) / **Caveat** (C# mobile experimental) | MIT |
| **Unity 6** | C# | **Good** (UI Toolkit `MultiColumnListView`) | **Excellent** | **High** (heavy to style) | **Low–Moderate** (large engine overhead) | **Moderate** (plugins / AOT care) | **Strong** | **Excellent** | Free < $200k (Unity Personal) |
| **C + SDL3 / Clay (+ ImGui)** | C (+ C++ for ImGui) | **Poor** (Clay: DIY) / **Dev-tool Good** (ImGui) | **Very Good** (manual renderer) | **Low–Moderate** (high effort) | **Low** (text/layout/input DIY) | **Excellent** (SQLite C amalgamation) | **Strong** (DIY build) | **Hard** (SDL3 great; raylib iOS community; ImGui touch DIY) | zlib / MIT / PD |
| **C++ + Qt** | C++ | **Excellent** (`QTableView`) | **Good** (`QPainter` / Qt Quick) | **High** (desktop-native) | **Moderate** | **Excellent** (built-in SQLite driver) | **Strong** | **Licensing Risk** (LGPL static linking vs commercial $) | LGPLv3 / Commercial |
| **Rust (egui / iced / Bevy)** | Rust | **Fair** (`egui TableBuilder`; `iced table`) | **Good–Very Good** | **Low–Moderate** (utilitarian by default) | **Low–Moderate** | **Excellent** (`rusqlite` / `sqlx`) | **Strong** | **Mixed** (egui/Bevy OK; iced experimental) | MIT / Apache-2.0 |
| **Hybrid: Rust/C Core + Flutter/Tauri** | Rust/C + Dart/TS | Inherits UI layer | Inherits UI layer | Inherits UI layer | **Moderate–High** (2 toolchains if Flutter; natural in Tauri) | **Excellent** | **Strong** | **Good–Excellent** | OSS |

---

## 6. Recommendation Tiers (Decision Input — Not Final Decision)

These tiers frame the tradeoffs for the upcoming human grilling ticket based on stated priorities (solo backend engineer, macOS-first, data-heavy + crisp UI, future mobile path):

### Tier 1 — Strongest Fit for This Specific Game
- **Tauri v2 + TypeScript/Web (React/Svelte/Solid)** — Best possible tooling for dense sortable tables, typography, forms, and fast solo iteration; mirrors the proven Basketball GM precedent; gives an optional Rust backend/core for free whenever desired. Main risk to grill: avoiding generic web aesthetics and handling mobile WebView/layout reflow later.
- **Flutter (Dart, optionally with Rust core via `flutter_rust_bridge`)** — Best unified cross-platform story for macOS → iOS/Android with zero WebView quirks, native Metal-backed `CustomPainter` for 2D court visuals, solid `TableView` virtualization, and strong reactive SQLite (`drift`). Main risk to grill: learning Dart + fewer turnkey spreadsheet widgets than the web ecosystem.

### Tier 2 — Viable Depending on Personal Taste & Goals
- **Godot 4 (GDScript)** — Attractive if you specifically want to learn a game engine and lean heavier into rich animated 2D match presentation over spreadsheet depth. Avoid relying on C# in Godot 4 if iOS/Android is a firm requirement while export remains experimental.
- **Unity 6 (UI Toolkit + C#)** — Technically very capable (virtualized `MultiColumnListView`, strong mobile export, free Personal tier with no splash screen), *if* you specifically want C# and commercial game-engine tooling (accepting the editor weight and *FM25*-style UI complexity).

### Tier 3 — Only If Low-Level Craft / Engine Building Is an Explicit Goal
- **Pure C (SDL3 / raylib / Clay / cimgui)** or **Rust GUI (`egui` / `iced` / `bevy_ui`)** — Great for learning, minimal dependencies, and total control. Poor ROI on solo dev hours if the primary goal is shipping a polished, editorial, mobile-friendly basketball manager. *(If you still want C/Rust ergonomics, prefer using it as a **simulation core** under a Tier 1 UI.)*
- **C++ + Qt** — Strong desktop tables, weak fit for closed-source solo mobile due to LGPL static-linking/commercial licensing friction.

### Questions to Bring Into the Tech-Stack Grilling Ticket
1. Is **enjoying low-level craft (C/Rust)** a higher priority than **reaching a playable, polished v1 quickly**?
2. Which **existing language muscle memory** do you want to leverage (TS/JS, Dart, Rust, C/C++, C#)?
3. How interactive/animated will the **2D live court** be vs. **GM spreadsheets, draft boards, and newsroom cards**?
4. Do you want a **single unified language** first (with an escape hatch to FFI later), or a **Rust core from day one** (e.g., via Tauri v2)?
5. How firm is the **iOS/Android** target—personal sideload/TestFlight companion app, or potential App Store/Play Store release?

---

## 7. Primary Sources

- **Godot Engine:**
  - [Godot `LICENSE.txt` (MIT)](https://github.com/godotengine/godot/blob/master/LICENSE.txt)
  - [Godot Docs — C# Basics & Platform Limitations](https://docs.godotengine.org/en/stable/tutorials/scripting/c_sharp/c_sharp_basics.html)
  - [Godot Docs — Exporting for iOS](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_ios.html)
  - [Godot Docs — `Tree` Control Node](https://docs.godotengine.org/en/stable/classes/class_tree.html)
  - [Godot Docs — `ItemList` Control Node](https://docs.godotengine.org/en/stable/classes/class_itemlist.html)
  - [`2shady4u/godot-sqlite` GDExtension](https://github.com/2shady4u/godot-sqlite)
- **Unity:**
  - [Unity Personal & Licensing](https://unity.com/products/unity-personal)
  - [Unity Docs — `MultiColumnListView`](https://docs.unity3d.com/ScriptReference/UIElements.MultiColumnListView.html)
  - [Football Manager — FM25 Development Update / Cancellation (Feb 2025)](https://www.footballmanager.com/news/development-update-football-manager-25)
- **C / C++ / Low-Level Native:**
  - [SDL3 Docs — Supported Platforms](https://github.com/libsdl-org/SDL/blob/main/docs/README-platforms.md)
  - [SDL3 Docs — macOS](https://github.com/libsdl-org/SDL/blob/main/docs/README-macos.md)
  - [SDL3 Docs — iOS (`SDL3.xcframework`)](https://github.com/libsdl-org/SDL/blob/main/docs/README-ios.md)
  - [SDL3 Docs — Android](https://github.com/libsdl-org/SDL/blob/main/docs/README-android.md)
  - [raylib Repository & Wiki](https://github.com/raysan5/raylib) ([Wiki](https://github.com/raysan5/raylib/wiki))
  - [`nicbarker/clay` — Single-Header C UI Layout Library](https://github.com/nicbarker/clay)
  - [`ocornut/imgui` — Dear ImGui](https://github.com/ocornut/imgui)
  - [`dearimgui/dear_bindings` — Official C API Generator](https://github.com/dearimgui/dear_bindings)
  - [HarfBuzz Text Shaping Engine](https://harfbuzz.github.io/)
  - [SQLite Amalgamation](https://www.sqlite.org/amalgamation.html) & [Public Domain Dedication](https://www.sqlite.org/copyright.html)
  - [Qt Licensing (LGPLv3 / Commercial)](https://www.qt.io/qt-licensing)
  - [Out of the Park Developments](https://www.ootpdevelopments.com/)
- **Rust:**
  - [Bevy Engine (`bevy_ui`)](https://bevy.org/)
  - [`emilk/egui`](https://github.com/emilk/egui) & [`egui_extras::TableBuilder`](https://docs.rs/egui_extras/)
  - [`iced-rs/iced`](https://github.com/iced-rs/iced)
- **Flutter:**
  - [Flutter Docs — Impeller Rendering Engine](https://docs.flutter.dev/perf/impeller)
  - [Flutter Docs — `CustomPainter`](https://api.flutter.dev/flutter/widgets/CustomPainter-class.html)
  - [`two_dimensional_scrollables` (`TableView`)](https://pub.dev/packages/two_dimensional_scrollables)
  - [Drift (Reactive SQLite for Dart/Flutter)](https://drift.simonbinder.eu/)
- **Tauri v2 & Web:**
  - [Tauri v2 Architecture](https://v2.tauri.app/concept/architecture/)
  - [Tauri v2 SQL Plugin (`tauri-plugin-sql`)](https://v2.tauri.app/plugin/sql/)
  - [TanStack Table](https://tanstack.com/table) & [TanStack Virtual](https://tanstack.com/virtual)
  - [`zengm-games/zengm` (Basketball GM Source)](https://github.com/zengm-games/zengm)
  - [Basketball GM / ZenGM Blog](https://basketball-gm.com/blog/)
- **Hybrid FFI & Core Bindings:**
  - [`fzyzcjy/flutter_rust_bridge`](https://github.com/fzyzcjy/flutter_rust_bridge) ([Guide](https://cjycode.com/flutter_rust_bridge/))
  - [`mozilla/cbindgen`](https://github.com/mozilla/cbindgen)
  - [`mozilla/uniffi-rs`](https://github.com/mozilla/uniffi-rs)
  - [`wasm-bindgen/wasm-bindgen`](https://github.com/wasm-bindgen/wasm-bindgen)
