# `pocket-distro/ops`

Reusable **\$0/month** GitHub Actions CI, automated upstream-sync workflows, cross-app regression matrix, and fork tooling for the [`pocket-distro`](https://github.com/pocket-distro) suite.

Because every `pocket-distro/*` repository is public, GitHub-hosted runners (`ubuntu-latest`, `macos-15`) cost **\$0/month**.

---

## Reusable Workflows (`.github/workflows/`)

| Workflow | Purpose |
| :--- | :--- |
| [`reusable-sync-upstream.yml`](.github/workflows/reusable-sync-upstream.yml) | Checks upstream drift on `ubuntu-latest`, fast-forwards the mirror branch (`upstream-main`), rebases onto `sync/upstream-<shortsha>`, runs build/tests on `macos-15` only when upstream actually moved, and opens/updates a summary PR — **or** aborts cleanly and opens one deduplicated conflict issue listing exact conflicted files + local rebase commands. **Never force-pushes `main` or `fork_branch`.** |
| [`reusable-regression-matrix.yml`](.github/workflows/reusable-regression-matrix.yml) | Runs `lms-core` `cargo test --workspace --locked` + `swift test`, then fans out (`fail-fast: false`) across registered adapted forks, overriding the pinned `lms-core` SHA to the candidate commit and running targeted adapter tests. |
| [`reusable-no-prs.yml`](.github/workflows/reusable-no-prs.yml) | Polite early-foundation PR guard that thanks external contributors and links to the docs and contributing status while skipping bots, maintainers, and automated `sync/*` / `bump/*` PRs. |

---

## Caller Templates (`templates/`)

Drop the matching template into `.github/workflows/` of each repo:

- [`templates/hex-sync.yml`](templates/hex-sync.yml) → `pocket-distro/hex` (`anomalyco/hex@dev` → `feat/shared-speech`)
- [`templates/skyfall-sync.yml`](templates/skyfall-sync.yml) → `pocket-distro/skyfall` (`PycKamil/skyfall@main` → `feat/shared-speech`)
- [`templates/jan-sync.yml`](templates/jan-sync.yml) → `pocket-distro/jan` (`janhq/jan@main` → `main`)
- [`templates/lms-core-regression.yml`](templates/lms-core-regression.yml) → `pocket-distro/lms-core`

---

## Suite Manifest (`suite-manifest.json`)

Tracks all 10 suite slots across Waves 1–3 with upstream repos, branches, integration status, and adapter build/test commands:

- **Wave 1 (active):** `hex` (adapted), `skyfall` (adapted), `jan` (forked)
- **Waves 2–3:** 7 reserved slots marked `status: "planned"` until selected and forked

---

## Check Upstream Drift Locally

Requires `gh` (authenticated) and `python3`:

```bash
./scripts/check-upstream-drift.sh
./scripts/check-upstream-drift.sh --json
```

Outputs how many commits behind (and ahead of) upstream each active fork in `suite-manifest.json` currently is, along with the upstream HEAD short SHA and GitHub compare status.

---

## Branch Convention Across Forks

```text
upstream-main        # fast-forward-only mirror of upstream's default branch
<fork_branch>        # integration branch (never force-pushed by CI)
sync/upstream-<sha>  # ephemeral rebase staging branch opened as a PR
bump/lms-core-<sha>  # ephemeral PR branch updating the pinned lms-core SHA
```

---

## License

MIT — see [LICENSE](LICENSE).
