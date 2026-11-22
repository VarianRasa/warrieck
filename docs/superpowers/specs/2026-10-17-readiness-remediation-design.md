# Warrieck Agent Readiness Remediation Design

## Intent

Improve the Flutter repository so autonomous contributors can understand, set up, validate, and safely change it. Address evidence-backed repository-local readiness gaps without adding placeholders or claiming external controls that are not enabled.

## Goals

- Document agent setup, architecture, commands, conventions, and a complete local interactive QA path.
- Make formatting, static analysis, and tests repeatable locally and in CI.
- Add meaningful integration/coverage/quality checks where the current Flutter app supports them.
- Prepare repository configuration for security, dependency updates, issues, pull requests, and releases.
- Reassess each readiness criterion against actual configuration and test evidence after changes.

## Non-goals and anti-goals

- Do not publish releases, deploy, change GitHub settings, create labels, or enable external services without separate explicit approval.
- Do not add empty placeholder configuration to gain a score.
- Do not invent analytics collection, feature flags, Sentry/alerting, CODEOWNERS identities, privacy claims, or secrets.
- The user explicitly authorized the requested readiness repairs, including narrowly scoped edits to existing untracked project files. Preserve unrelated contents; do not stage, commit, or remove files.
- Do not add dependencies without verifying that an existing Dart/Flutter capability cannot meet the need and that the package is maintained and compatible.

## Constraints

- Keep the project Flutter/Dart and preserve its Firebase-optional, local-first runtime behavior.
- Keep external GitHub/CI/release configurations inactive until the user reviews and enables them.
- Every quality gate must run with documented commands and produce a clear nonzero failure on violations.
- Validate all touched Dart code with `dart format`, `flutter analyze`, and focused tests; run the full test suite where feasible.
- No commits or external writes.

## Design calls

- Use documented Flutter/Dart commands as the primary quality toolchain; avoid introducing a second formatter or redundant linter.
- Prefer SDK/local scripts and GitHub workflow definitions that report rather than mutate application data.
- Treat platform-only signals as blockers when they require owner identity, repository permissions, production credentials, privacy decisions, or user consent.
- Preserve the earlier formatter change and include it in the final validation.
