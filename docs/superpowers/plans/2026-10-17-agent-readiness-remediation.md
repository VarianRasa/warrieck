# Agent Readiness Remediation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Improve every readiness area that can be genuinely addressed in the repository and identify external/product decisions that block the rest.

**Architecture:** Retain Flutter/Dart as the sole app toolchain. Use a checked-in agent guide, local quality hooks, and CI checks for reproducible validation. Keep external service/release configurations reviewable and inactive until separately authorized; do not fabricate product capabilities.

**Tech Stack:** Flutter, Dart, GitHub Actions configuration, pre-commit configuration, existing Firebase integration.

**Spec:** `docs/superpowers/specs/2026-10-17-readiness-remediation-design.md`

## Global Constraints

- Preserve Firebase-optional local-first behavior.
- Do not activate external services, publish, deploy, alter GitHub settings, or write to remote services.
- Do not add an unverified or unnecessary dependency.
- Preserve existing untracked user work; no cleanup, staging, or commits.
- Every claimed signal must have source/configuration evidence or a successful validation command.

## Review Focus

- Fresh clone missing Flutter setup or Firebase configuration: document local fallback and platform prerequisites in `AGENTS.md` and verify the documented commands.
- Existing project files are untracked: make only narrow, reviewed file changes; inspect status and diff after each work package.
- UI integration tests may depend on plugins/platforms: prove a bounded test path before adding CI requirements.
- Coverage/complexity gates can lock in weak baselines: measure current state first and choose enforceable thresholds without lowering existing quality.
- External actions can publish or expose data: prepare definitions only where needed and keep them manual/inactive pending approval.

---

### Task 1: Agent setup and local quality hooks

**Files:**
- Create: `AGENTS.md`
- Create: `.githooks/pre-commit`
- Modify: `README.md`
- Existing formatter configuration: `analysis_options.yaml`

- [x] Document prerequisites, `flutter pub get`, platform configuration, local-first fallback, build/analyze/test/format commands, architecture map, Dart naming/style conventions, and a concrete browser QA flow in `AGENTS.md`.
- [x] Configure local pre-commit hooks that run the formatter check, `flutter analyze`, and Flutter tests; enable them in this clone and verify installation.
- [x] Link the agent guide and setup instructions from README without duplicating long guidance.
- [x] Verify formatter/analyzer and execute the installed hook, which ran the full test suite successfully.

### Task 2: Reproducible CI and test evidence

**Files:**
- Create: `.github/workflows/quality.yml`
- Create or modify: `integration_test/` only if the existing app can be exercised without production Firebase credentials.
- Create: a coverage threshold checker/configuration only after measuring the current baseline.

- [x] Confirmed a pinned Flutter action and SDK toolchain; measured full-suite coverage before setting a gate.
- [x] Added a manual-only workflow for formatting, source limits, agent-guide validation, analyzer, tests with coverage, and test-duration reporting. It grants only `contents: read` and has no deploy steps or credentials.
- [x] Added and tested an LCOV parser/coverage gate with a 40.0% minimum; current application baseline is 40.16% (2,035/5,067 lines).
- [x] Did not add a device integration test: project integration initializes Firebase and anonymous auth on browser/app startup, and safely exercising an actual device integration flow would cross the external-service boundary. Existing isolated widget tests cover UI components; full interactive QA remains unverified because the browser-rendered app showed a blank viewport in this environment.
- [x] Ran local format, analyzer, source checks, agent-guide check, full tests, and coverage enforcement successfully.

### Task 3: Repository governance and dependency/security configuration

**Files:**
- Modify: `.gitignore`
- Defer: `.github/dependabot.yml` until explicit approval because it can open remote PRs automatically.
- Create: `.github/ISSUE_TEMPLATE/` structured templates
- Create: `.github/pull_request_template.md`
- Create: `.github/workflows/` security/quality checks only where non-mutating and appropriate
- Optional: `CODEOWNERS` only after a real owner identity is confirmed.

- [x] Extended ignore rules for secrets, Flutter artifacts, dependencies, OS files, and local browser/Firebase artifacts while keeping `.env.example` unignored.
- [x] Added actionable bug, feature, question, and PR templates; added `CODEOWNERS` for the repository owner.
- [x] Added file-size and TODO/FIXME/XXX-with-issue-reference checks; analyzer reports dead/unused code; test and CI hooks enforce these checks.
- [ ] Dependency update automation deferred until explicit approval because it opens remote PRs automatically.
- [ ] Complex metrics, duplication, unused-dependency, bundle-size analysis, labels, and branch protection are not configured; no vetted, no-cost compatible tool or external owner approval was established in this pass.

### Task 4: Runtime observability, privacy, and readiness re-evaluation

**Files:**
- Inspect/modify only if justified: `lib/main.dart`, focused `lib/services/` modules, `FIREBASE_SETUP.md`, and agent documentation.
- Update the readiness report only after implementation and verification.

- [x] Reviewed Firebase initialization and local fallback; retained existing behavior and did not add unreviewed logging/analytics or expose user identifiers.
- [x] Recorded client-only signals (health endpoints, service circuit breakers, native/device integration) as inapplicable or unverified rather than adding dummy implementations.
- [x] Deferred platform-dependent settings and product decisions, including GitHub branch protection/secret scanning/labels, dependency update automation, analytics, alerting, crash reporting, release automation, privacy policy, and service credentials.
- [x] Re-ran format, source-limit checks, agent-guide validation, analyzer, the installed pre-commit gate (74 tests), coverage enforcement (40.16%), YAML parsing, and a production web build.
- [x] Obtained a clean read-only review of the authored files. Updated readiness report is submitted after verifying the current exact criterion evidence.
