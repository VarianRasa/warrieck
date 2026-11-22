## Summary

Describe the user-visible behavior or maintenance change and why it is needed.

## Validation

- [ ] `dart format --output=none --set-exit-if-changed lib test tool`
- [ ] `flutter analyze`
- [ ] Focused tests, then `flutter test` when appropriate
- [ ] Manual QA performed for user-facing changes, with platform noted

## Risk and data handling

- Platforms affected:
- Firebase/local-storage impact:
- Secrets or personal data in logs/screenshots: none (confirm before submitting)
- Rollback or recovery notes:
