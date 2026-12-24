# Security policy

## Reporting a vulnerability

Please **do not** open a public issue for a security problem. Instead, use GitHub's private reporting:

1. Go to the repository's **Security** tab.
2. Choose **Report a vulnerability**.
3. Describe the problem, the steps to reproduce it, and the Windows version you tested on.

If that option is not available, open an issue that only says you have a security report, without the details, and the maintainer will get in touch.

## What to include

- The MG Toolkit version (shown in the window title or in `CHANGELOG.md`).
- The option number you ran, or the command you used (`--opcion N`, `--consola`, `--dry-run`).
- Whether you ran it as administrator.
- Expected and actual behaviour.

## Scope

In scope: anything that lets a user without administrator rights change system settings, run code with higher rights, read or change files the user should not reach, or expose saved credentials.

Out of scope: changes that MG Toolkit makes on purpose and documents in the manual, unless they can be made without the user's confirmation.

## Current limits

Some changes are not yet recorded so they can be undone. The manual and the "What cannot be undone" section of the README list them.

Testing is limited: the automated tests run without administrator rights, and not every option has been run on a real Windows installation.
