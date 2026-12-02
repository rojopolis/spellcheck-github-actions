# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What This Project Is

A GitHub Action that spell checks Python, Markdown, and Text files using [PySpelling](https://facelessuser.github.io/pyspelling/). The action runs inside a Docker container (`jonasbn/github-action-spellcheck`) and is published to GitHub Marketplace and DockerHub.

## Architecture

The action has three core components that work together:

1. **`entrypoint.sh`** — the Docker `ENTRYPOINT`. Reads action inputs (passed as `INPUT_*` env vars), discovers the spellcheck config file, builds and runs the `pyspelling` CLI command. Handles source file parsing (space/quote-delimited), spell checker selection (`aspell`/`hunspell`), and optional artifact output.

2. **`pwc.py`** — a Python helper that validates whether a candidate file matches the `sources:` glob patterns in the PySpelling YAML config. Called per-file from `entrypoint.sh` to decide whether to skip files that don't match the configured patterns.

3. **`Dockerfile`** — builds from `python:3.14.x-slim-trixie`, installs aspell/hunspell and all supported language packages via `apt-get`, then installs Python dependencies from `requirements.txt`. The working directory inside the container is `/tmp` (the checked-out repository is mounted there).

**Action inputs** (`action.yml`) map to env vars in the container:
- `config_path` → `INPUT_CONFIG_PATH`
- `source_files` → `INPUT_SOURCE_FILES`
- `task_name` → `INPUT_TASK_NAME`
- `output_file` → `INPUT_OUTPUT_FILE`
- `spell_checker` → `INPUT_SPELL_CHECKER`
- `skip_dict_compile` → `INPUT_SKIP_DICT_COMPILE`

**Config file discovery order** (first match wins): `.spellcheck.yml`, `.spellcheck.yaml`, `spellcheck.yml`, `spellcheck.yaml`, `.pyspelling.yaml`, `.pyspelling.yml`.

## Development Commands

### Build Docker image locally

```bash
docker build -t jonasbn/github-action-spellcheck:local .
```

### Run spellcheck locally (against this repo)

```bash
# Using Docker
docker run -it -v $PWD:/tmp jonasbn/github-action-spellcheck:local

# Against a config at a non-default path (skips discovery order)
docker run -it -v $PWD:/tmp -e INPUT_CONFIG_PATH="path/to/config.yaml" jonasbn/github-action-spellcheck:local

# Using pyspelling directly (requires local install)
pyspelling -c spellcheck.yaml
```

### Inspect what's actually installed in a published image

The published image can lag `requirements.txt` (Docker layer caching, manual DockerHub releases via `scripts/build.pl`). To check the real installed versions rather than trusting the file:

```bash
docker pull jonasbn/github-action-spellcheck:0.x.x   # tag from action.yml
docker run --rm --entrypoint pip3 jonasbn/github-action-spellcheck:0.x.x list
```

### Run tests

Tests use [Bats](https://github.com/bats-core/bats-core) and require the Docker image built as `:local`:

```bash
bats test/test.bats
```

> **Note:** All Bats tests use `-it` (interactive TTY). When run non-interactively (e.g. from a script or CI without a terminal), tests 1–5 fail with "cannot attach stdin to a TTY-enabled container" — this is a pre-existing limitation, not a regression. Use `docker run -v $PWD:/tmp jonasbn/github-action-spellcheck:local` as the reliable non-interactive smoke test.

Run a single test:

```bash
bats --filter "can do basic run using Docker image without any input files" test/test.bats
```

### Lint

```bash
# Markdown linting
markdownlint '**/*.md'

# Shell script linting
shellcheck entrypoint.sh

# Perl linting (scripts in scripts/ and prototypes/)
perlcritic scripts/build.pl
```

### Pre-commit hooks

```bash
pre-commit run --all-files
```

Hooks enforce: trailing whitespace, end-of-file newlines, YAML/JSON validity, sorted `wordlist.txt`, and markdownlint.

### Update Python dependencies

`requirements.txt` is generated from `requirements.in` via [pip-tools](https://github.com/jazzband/pip-tools) — do not hand-edit `requirements.txt` directly, since manual edits to individual transitive pins (e.g. bumping `bracex` without checking what `wcmatch` actually requires) is what caused issue #378.

```bash
pip install pip-tools

# Bump everything to the latest mutually compatible versions
pip-compile requirements.in --output-file=requirements.txt --strip-extras --upgrade

# Bump only specific packages, leaving all other pins untouched
pip-compile requirements.in --output-file=requirements.txt --strip-extras --upgrade-package <name>
```

Run this with the same Python minor version as the Dockerfile's base image (check `FROM python:3.14.x-slim-trixie`) so resolved versions match what actually installs in the container. After regenerating, rebuild the local image and rerun the smoke test to confirm.

## Key Files

- `spellcheck.yaml` — this repo's own PySpelling config (checks `**/*.md`, excludes `venv/`, `CLAUDE.md`, and `.claude/**/*.md`)
- `wordlist.txt` — custom dictionary for this repo's spellcheck (must stay sorted; pre-commit enforces this)
- `constraint.txt` — pip version constraints for reproducible builds
- `requirements.in` — direct Python dependencies (`pyspelling`, `pymdown-extensions`); source of truth for `requirements.txt`
- `requirements.txt` — fully pinned dependency set (direct + transitive) installed in the Docker image, generated from `requirements.in` via `pip-compile` — do not hand-edit
- `dictionary.dic` — aspell dictionary file (binary format, used during image build)
- `examples/` — example PySpelling configurations for Markdown, Python, and plain text

## Releasing

### Credentials

- GHCR (CI): uses `GITHUB_TOKEN` — no PAT required, never expires.
- DockerHub (local): uses your local `docker login` session. Verify it is valid before running `build.pl` (`docker login`).

The Docker image is published via the `docker-build.yml` workflow on push to `master` or on any tag. Tags trigger semver-tagged image builds. The `action.yml` points to a digest-pinned image reference (`docker://jonasbn/github-action-spellcheck:X.Y.Z@sha256:...`) and must be updated manually when the image's content changes.

**Always use the release-prep skill** (`.claude/skills/release-prep/SKILL.md`) when preparing a release. The skill has `disable-model-invocation: true` — it cannot be called via the Skill tool; follow its steps manually. Key points:
- `build.pl` requires exactly one of `--build-only`/`--skip-docker`; there is no flagless mode.
- Verify a `CHANGELOG.md` entry exists for the version before doing anything else — in particular, before `--build-only`, which already pushes the version-specific image tag to Docker Hub (floating `vN`/`latest` tags are only moved later, by `--skip-docker`).
- If the Docker image's content is changing (any change to the `Dockerfile`, its apt/pip dependencies, or a file it `COPY`s: `entrypoint.sh`, `requirements.txt`, `constraint.txt`, `spellcheck.yaml`, `pwc.py`, `check_wordlists.py`, `summarize.py`): run `perl scripts/build.pl --build-only $VERSION` *first* — before opening the release-prep PR. It builds and pushes only the version-specific image tag (never `vN` or `latest`), then prints the version's digest. Put that digest into `action.yml`'s `image:` value as part of the PR below. (If the image is unchanged, e.g. a version-number-only release like `1.0.1`, skip this — leave `action.yml`'s `image:` as-is.)
- Update all `uses: rojopolis/spellcheck-github-actions@X.Y.Z` references in `README.md`. Do **not** update `@v0` references — these are floating major-version tags and intentionally unpinned.
- Open a **PR** for the `action.yml`/`README.md`/`CHANGELOG.md` changes — do not commit directly to `master`.
- After the PR merges, run `perl scripts/build.pl --skip-docker $VERSION` to tag and publish the release (promotes the floating Docker tags `vN`/`latest` from the digest-pinned image, moves the floating git tag, pushes git tags, creates the GitHub release). It requires `action.yml`'s image to already be digest-pinned, which both cases above satisfy.
- Once the release is actually tagged and published (check `gh release list --repo rojopolis/spellcheck-github-actions`), update the wiki's Sunset Schedule Gantt chart (see below).

### Wiki

The wiki (https://github.com/rojopolis/spellcheck-github-actions/wiki) is a plain git repo — clone/push via `git@github.com:rojopolis/spellcheck-github-actions.wiki.git` (SSH; anonymous HTTPS clone is read-only).

- `Home.md` has a Mermaid `gantt` chart ("Sunset Schedule for Spellcheck GitHub Action") with one bar per release, dated from `CHANGELOG.md`. Per release, once it's actually published (not just merged):
  - Add `Release X.Y.Z  :X.Y.Z, YYYY-MM-DD, 365d` using the release date.
  - Move the `latest (unstable)` line's start/end dates to that same release date.
  - Extend that release's major floating-tag bar (`Release v0`, `Release v1`, ...) end date to `release date + 365d` — each major's floating tag moves independently to its own newest release, so only the bar for the major actually being released needs extending.
- `Releasing.md` has a separate Mermaid flowchart of `scripts/build.pl`'s control flow — only needs updating if that script's logic actually changes, not on every release.

## Dependabot Gotchas

- Dependabot may propose Python pre-release images (e.g. `3.15.0b2` — `b` = beta). Close these by commenting `@dependabot ignore this minor version` on the PR.
- The pip ecosystem entry in `.github/dependabot.yml` uses `versioning-strategy: lockfile-only`, which expects a `requirements.in` (manifest) + `pip-compile`-generated `requirements.txt` (lockfile) pair. Dependabot will bump transitive pins in `requirements.txt` on schedule but won't touch the exact versions pinned in `requirements.in` — bump those manually when a direct dependency (`pyspelling`, `pymdown-extensions`) needs a deliberate update.

## README YAML Examples

- Inputs under `with:` in workflow YAML examples must be indented 2 spaces relative to `with:`. This has been a recurring source of invalid examples.
- Don't trust a reviewer's (e.g. Copilot's) "this is invalid YAML" claim at face value — verify with `python3 -c "import yaml; yaml.safe_load(open('README.md').read())"` on the extracted block. Same-indentation block sequences (list items aligned with their parent key) are valid YAML even though they look wrong; the real issue is usually inconsistency with this file's convention, not invalidity.

## Working on Open Branches

- Branches behind open PRs may receive direct pushes from the user (e.g. resolving a merge conflict via the GitHub UI) while a session is in progress. A local `git push` can be rejected as a result — `git fetch` and merge (don't force-push) before retrying.
