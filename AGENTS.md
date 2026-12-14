# AGENTS.md: Operational Invariants & System Guidelines

## 1. Repository & Asset Policy
- **SENSITIVE ASSETS**: Never stage or commit custom wake-word models, audio samples, or sensitive credentials.

## 2. Reified Event-Typestate Architectural Rules
All state machines in this codebase (`satellite_fsm.nim` and `nim-typestates`) must adhere to the 5 Reified Event-Typestate rules:

1. **Zero-Variable-Branching Invariant (Event Reification)**:
   - No state transition handler may inspect the *type* of an event with an `if` or `case` statement.
   - The pairing of `(State S, Event E)` must immediately instantiate a dedicated state type $S_E$.
   - Any dynamic payload evaluation (e.g. error strings, wake-word names) occurs in an explicit, typed Evaluation State (e.g. `ReplyingBargeInAttempted`).
2. **Synchronous Run-to-Completion Transitions**:
   - State transitions must be 100% synchronous and instantaneous.
   - Asynchronous jobs (network I/O, audio streaming, LLM inference) are never awaited inside state transitions; they are kicked off detached and post completion events back to the queue.
3. **Total Event Accounting**:
   - Every state must explicitly declare what happens for every possible event in the system.
   - Unhandled events must transition through an explicit `*Ignored` state or fail compile-time validation. No silent event drops.
4. **Decoupled Transport Supervision**:
   - Transport/network health is a supervisory observer, not an enum value inside the voice lifecycle FSM.
   - Grace periods (e.g. 3-second debounce) prevent fleeting ping drops from corrupting active voice queries.
5. **Deterministic Hardware / LED Binding**:
   - The LED ring and hardware registers are pure projections of the current FSM state.

## 3. Build & Test Commands

The justfile is the canonical command surface. Don't memorize `nimble` invocations.

| Task | Command | Notes |
|---|---|---|
| Setup | `just setup` | Installs project dependencies |
| Run tests | `just test` | Discovers and runs all test files via nimble test |
| Fast unit tests | `just test-fast` | Bundles pure unit suites (`tests/unit/` or non-`*_integration.nim`) into one binary |
| Lint | `just lint` | nph --check + nimble check |
| Auto-format | `just fmt` | nph (in-place) |
| Build release | `just build` | nimble build -d:release |

## 4. Toolchain & Operational Conventions

- **src layout:** importable code lives under `src/typestates.nim` and `src/typestates/`.
- **Testing:** stdlib `unittest` discovered via `just test`.
- **Bounded test suites:** every Nim test task routes through `runSuite` in `typestates.nimble`, which runs each compiled suite under GNU `timeout --kill-after=10 <secs>` (default 300s) with stdin from the null device. Never add raw `nim c -r` / `nim r` calls to test tasks. Give heavy suites an explicit budget (`runSuite(file, timeoutSec = 600)`). `TYPESTATES_TEST_TIMEOUT=<secs>` overrides the budget; `=0` is the only opt-out and is for local debugging only. Without GNU `timeout`/`gtimeout` (stock macOS, Windows) the runner falls back to the portable `scripts/bounded_run.nim` (compiled once into `nimcache/tools/`), so suites stay bounded with no extra installs; `TYPESTATES_FORCE_PORTABLE_TIMEOUT=1` forces that fallback (used to test it where GNU `timeout` exists). The task only refuses to run if that helper fails to compile.
- **Fast bundled unit tests (`just test-fast` / `nimble testFast`):** place pure unit suites under `tests/unit/t*.nim` (or mark heavy integration suites as `tests/*_integration.nim`). `just test-fast` compiles matching unit suites into one binary under `nimcache/megatest.nim` with the same wall-clock timeout, while `just test` runs every suite individually.
- **Cross-workspace compiler caching:** `config.nims`, `.envrc`, and CMake apply `-ffile-prefix-map` (mapping the physical checkout root to `/typestates`) and configure `ccache` with `CCACHE_BASEDIR` and `CCACHE_NOHASHDIR=1`, while keeping `NIMCACHE` isolated per workspace (`nimcache/`). Set `CCACHE_DISABLE=1` or `POLYFORM_NO_CCACHE=1` to bypass `ccache`.
- **Formatting authority:** `nph` is the only formatter (pinned to v0.7.0 in pre-commit, ci.yml, and Setup). Do not hand-format.
- **Pre-commit guard:** `pre-commit` in CI and on commit (`nph`, `nimble check`, YAML, file hygiene).
- **Dependencies:** Automated exclusively via Renovate (`.github/renovate.json`) with necessary-only `rangeStrategy: "update-lockfile"` and `**/*.nimble` rules for `elijahr/renovate` (GitHub native Dependabot security alerts remain enabled at the repository level).
- **The justfile is the canonical command surface:** `nimble` is an implementation detail. Add new dev workflows as `just` recipes, not as ad-hoc shell commands in README.
