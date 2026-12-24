# Contributing to MG Toolkit

Thanks for helping. MG Toolkit is a single PowerShell-inside-a-batch file, so the rules below keep it simple to review.

## Before you start

- For a bug or an idea, open an issue first so we can agree on the change.
- For a security problem, follow [SECURITY.md](SECURITY.md) instead.

## Running the tests

The tests load the functions from `MG Toolkit.bat` without starting the program:

```bat
powershell -NoProfile -ExecutionPolicy Bypass -File tests\Run-Tests.ps1
```

The tests do not need administrator rights. Some checks, like the scheduled task and the protected `ProgramData` folder, can only be tested on a real Windows installation with administrator rights; say so in your pull request if you could not run them.

## Rules for `MG Toolkit.bat`

- Keep the file in **ASCII** (no accents in code; write `~a`, `~n` and similar in visible text, as the program already does).
- Keep **CRLF** line endings. The test suite checks both rules.
- Every option in the menu must be documented in `MANUAL.md`. The CI check fails if one is missing.
- Each option that changes something must record the original value so it can be undone, or say clearly in the manual that it cannot.
- Keep compatibility with PowerShell 5.1. Do not add features that need PowerShell 7 without discussing it first.

## Making a change

1. Keep each change small and focused, with one commit per change.
2. Add or update a test for behaviour you change.
3. Update `CHANGELOG.md` under the "Unreleased" heading and `MANUAL.md` if the behaviour a user sees changes.
4. Run the tests and confirm they pass.
5. Open a pull request that says what changed, why, and what you tested (and on which Windows version).

Commit messages are written in Spanish or English; keep the first line under 72 characters.

## Code of conduct

Be respectful and specific. Critique the code, not the person.
