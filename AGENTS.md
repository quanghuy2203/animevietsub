# Project Working Instructions

## Startup and context
- Read `STATE.md` first at the start of a new session.
- Read only the relevant sections of `MEMORY.md` and source files needed for the current task.
- Treat current source code and test results as authoritative; verify remembered facts when code may have changed.
- Use targeted searches (`rg`, `rg --files`) instead of broad repository reads.

## Persistent memory
- `MEMORY.md` contains stable architecture, requirements, decisions, and confirmed lessons.
- `STATE.md` contains only current progress, pending work, changed files, verification, and next steps.
- Create `ARCHITECTURE.md`, `DECISIONS.md`, `KNOWN_ISSUES.md`, or `LESSONS.md` only when details no longer fit compactly in active memory.
- Update memory after significant requirements, decisions, verified fixes, or completed milestones.
- Update only changed sections; remove stale or duplicate information.
- Keep `MEMORY.md` around 1000–1500 tokens and `STATE.md` around 300–500 tokens when possible.
- Never store passwords, API keys, signing certificates, provisioning profiles, session cookies, or other credentials.

## Development workflow
- Inspect Git status before changes and preserve unrelated user work.
- Make minimal, targeted changes; preserve existing behavior and avoid unnecessary dependencies or refactors.
- Do not modify application source code when working only on the memory system.
- Run checks and tests appropriate to the change; never claim completion without verification.
- Record confirmed mistakes and successful solutions, but do not store assumptions as facts.
- Ask before destructive, irreversible, security-sensitive, or high-risk actions.
- Keep responses concise and action-oriented.

## Project-specific constraints
- The project is intended to be a Swift iOS anime-viewing app built as an IPA through GitHub Actions.
- The requested content source is AnimeVietSub. Access from a foreign IP may trigger a verification page; do not attempt to bypass access controls or anti-bot protections. Prefer an authorized API, user-completed web verification, or a lawful server-side integration permitted by the provider.
- Do not commit signing secrets. Store Apple signing material only in encrypted GitHub Actions secrets when signing is configured.
