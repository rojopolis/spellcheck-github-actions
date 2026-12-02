# Two-Phase Release Flow for build.pl (`--build-only` / `--skip-docker`) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace `scripts/build.pl`'s retired no-flag default mode with a mandatory `--build-only` flag, so a release that changes the Docker image can be built and digest-pinned in `action.yml` *before* the git tag / GitHub release step, closing issue #439 without reintroducing issue #437.

**Architecture:** `main()` becomes a thin dispatcher: parse exactly one of `--build-only` / `--skip-docker` via a new pure `parse_build_flags`, validate via a new pure `validate_build_mode`, then hand off to one of two mode-specific subs — `build_only_release()` (build + push Docker images, print the new version's digest, touch nothing else) or `tag_and_publish_release()` (today's `--skip-docker` flow, unchanged: move the floating tag, push git tags, create the GitHub release). The old no-flag validation branch (`$image_version ne $version` against an undigested `action.yml`) is deleted outright — there is no third mode.

**Tech Stack:** Perl (`use strict`/`warnings`/`v5.10.0`/`autodie`/`version`), `Test::More` via `prove`, `perlcritic`.

**Spec:** This plan's own header + the approved design from GitHub issue #439 (summarized above); no separate design doc file was written since this is a small change per `superpowers:brainstorming`'s sizing.

## Global Constraints

- Perl: `use warnings; use strict; use v5.10.0; use autodie qw(:all); use version;` — match existing file header, no new `use` beyond what's already there.
- Exit-code checking: every new shell call goes through `run_or_die`/`capture_or_die` (never bare `system`/`qx`), per the file's existing convention.
- `perlcritic scripts/build.pl` must pass with no new violations (the project's documented lint command).
- No `return undef;` — bare `return;` only, per the project's existing PBP-driven fix in `action_yml_image_version`.
- Single-quote any new non-interpolated string literal (issue #443 is about existing violations, but new code must not add fresh ones).
- `--build-only` must never read or write `action.yml`. `--skip-docker` (now in `tag_and_publish_release`) must never build or push a Docker image.
- The removed no-flag mode must be a **hard error**, not a silent no-op or a silent fallback to either mode.

## Review Focus

- Passing both `--build-only` and `--skip-docker` together must die with a clear "choose exactly one" message, not silently honor one and ignore the other.
- Passing neither flag (the removed default mode — likely muscle memory from before this change) must die with a clear message naming both flags, not proceed with an undefined mode or an unrelated downstream error.
- An unrecognized `--something` flag (e.g. a typo of `--skip-docker`) must die with an explicit "unknown flag" message, not silently fall through and get parsed as the version argument (producing a confusing "not well-formed version" error instead of pointing at the typo).
- `docker buildx imagetools inspect`'s output can contain more than one line starting with `Digest:` once indentation is stripped by a naive scan (e.g. a nested `Config:`/layer section) — digest extraction must anchor to the unindented, top-level `Digest:` line only, not any occurrence of the substring.
- `--build-only` with a missing or malformed version argument must die via the same `Usage` / `validate_version_format` errors used today, not crash deeper inside the Docker build logic with a less clear error.

---

### Task 1: Flag parsing and mode validation

**Files:**

- Modify: `scripts/build.pl` (add `parse_build_flags`, `validate_build_mode`, near the other small pure helpers, above `main`)
- Test: `t/build.t`

**Interfaces:**

- Produces: `parse_build_flags(@args) -> ($build_only, $skip_docker, @rest)` — `$build_only`/`$skip_docker` are 0/1; dies with `"Unknown flag: $arg\n"` on any unrecognized arg starting with `--`; everything else passes through into `@rest` in order.
- Produces: `validate_build_mode($build_only, $skip_docker) -> 1` — dies with `"Choose exactly one of --build-only or --skip-docker, not both\n"` if both are true; dies with `"build.pl requires exactly one of --build-only or --skip-docker (the old no-flag mode has been retired - see issue #439)\n"` if both are false; returns `1` otherwise.
- Consumes (Task 3): `main()` will call both of these before dispatching to `build_only_release`/`tag_and_publish_release`.

- [ ] **Step 1: Write failing tests for `parse_build_flags`**

```perl
is_deeply([ parse_build_flags('--build-only', '1.0.0') ], [ 1, 0, '1.0.0' ], 'parses --build-only and leaves the version in @rest');
is_deeply([ parse_build_flags('--skip-docker', '1.0.0') ], [ 0, 1, '1.0.0' ], 'parses --skip-docker and leaves the version in @rest');
is_deeply([ parse_build_flags('1.0.0') ], [ 0, 0, '1.0.0' ], 'no flags leaves both false and the version untouched');
eval { parse_build_flags('--skip-dcoker', '1.0.0') };
like($@, qr/Unknown flag/, 'an unrecognized --flag dies instead of being parsed as the version');
```

- [ ] **Step 2: Run `prove -v t/build.t`, confirm these 4 fail** (function not defined)

- [ ] **Step 3: Implement `parse_build_flags`** in `scripts/build.pl`, per the Interfaces block above.

- [ ] **Step 4: Write failing tests for `validate_build_mode`**

```perl
is(validate_build_mode(1, 0), 1, 'build-only alone is valid');
is(validate_build_mode(0, 1), 1, 'skip-docker alone is valid');
eval { validate_build_mode(1, 1) };
like($@, qr/exactly one/, 'both flags together dies');
eval { validate_build_mode(0, 0) };
like($@, qr/retired/, 'no flags dies, naming the retired default mode');
```

- [ ] **Step 5: Run `prove -v t/build.t`, confirm these 4 fail**

- [ ] **Step 6: Implement `validate_build_mode`** in `scripts/build.pl`, per the Interfaces block above.

- [ ] **Step 7: Run `prove -v t/build.t`, confirm all 8 new assertions pass and no prior assertion regressed**

- [ ] **Step 8: Run `perlcritic scripts/build.pl`, confirm no new violations**

- [ ] **Step 9: Commit**

```bash
git add scripts/build.pl t/build.t
git commit -m "Add parse_build_flags/validate_build_mode for the two-phase release flow (#439)"
```

---

### Task 2: Digest extraction from `docker buildx imagetools inspect`

**Files:**

- Modify: `scripts/build.pl` (add `extract_digest_from_imagetools_output`, `docker_image_digest`, near the other helpers)
- Test: `t/build.t`

**Interfaces:**

- Produces: `extract_digest_from_imagetools_output($output) -> $digest_or_undef` — pure string function; matches only an unindented, top-of-line `Digest:` field (`^Digest:\s*(sha256:[0-9a-f]{64})\s*$` with `/m`, no `/s`); returns `undef` if no such line is present.
- Produces: `docker_image_digest($image) -> $digest` — shells out via `capture_or_die("docker buildx imagetools inspect $image")`, passes the output through `extract_digest_from_imagetools_output`, and `die "Could not determine digest for $image\n"` if that returns `undef`.
- Consumes (Task 3): `build_only_release` will call `docker_image_digest("jonasbn/github-action-spellcheck:$version")` after pushing.

- [ ] **Step 1: Write failing tests for `extract_digest_from_imagetools_output`**

```perl
my $digest_a = 'sha256:' . ('a' x 64);
my $digest_b = 'sha256:' . ('b' x 64);
is(
    extract_digest_from_imagetools_output("Name:      docker.io/jonasbn/github-action-spellcheck:1.0.0\nMediaType: application/vnd.docker.distribution.manifest.v2+json\nDigest:    $digest_a\n"),
    $digest_a,
    'extracts the top-level Digest line'
);
is(
    extract_digest_from_imagetools_output("Digest:    $digest_a\n\nConfig:\n  Digest: $digest_b\n"),
    $digest_a,
    'an indented Digest line under a nested section (e.g. Config) is not mistaken for the top-level one'
);
is(extract_digest_from_imagetools_output("Name: x\nMediaType: y\n"), undef, 'returns undef when there is no Digest line');
```

- [ ] **Step 2: Run `prove -v t/build.t`, confirm these 3 fail**

- [ ] **Step 3: Implement `extract_digest_from_imagetools_output`** in `scripts/build.pl`, per the Interfaces block above.

- [ ] **Step 4: Run `prove -v t/build.t`, confirm these 3 pass**

- [ ] **Step 5: Implement `docker_image_digest`** in `scripts/build.pl`, per the Interfaces block above. (No new test: it's a thin shell-out wrapper around `capture_or_die` + the already-tested pure function, matching how `current_commit` wraps `capture_or_die` elsewhere in this file without its own mocked test.)

- [ ] **Step 6: Run `perlcritic scripts/build.pl`, confirm no new violations**

- [ ] **Step 7: Commit**

```bash
git add scripts/build.pl t/build.t
git commit -m "Add digest extraction helpers for --build-only (#439)"
```

---

### Task 3: Restructure `main()` into `build_only_release` / `tag_and_publish_release`, retire the no-flag mode

**Files:**

- Modify: `scripts/build.pl:140-266` (the whole `main` sub, replaced; `targets_for`, `action_yml_image_reference`/`action_yml_image_version`/`action_yml_image_pinned_by_digest`, `run_or_die`, `capture_or_die`, `dockerhub_login_configured`, `current_commit`, `git_tag_exists_locally`/`_remotely`, `floating_tag_name` are all reused unchanged)

**Interfaces:**

- Consumes: `parse_build_flags`, `validate_build_mode` (Task 1); `docker_image_digest` (Task 2); `targets_for`, `action_yml_image_version`, `action_yml_image_pinned_by_digest`, `run_or_die`, `capture_or_die`, `dockerhub_login_configured`, `current_commit`, `git_tag_exists_locally`, `git_tag_exists_remotely`, `floating_tag_name` (all pre-existing, unchanged signatures).
- Produces: `build_only_release($version)` — builds and pushes every tag `targets_for($version, @all_tags)` returns, verifies each is visible on Docker Hub, then prints `$version`'s digest. No return value needed.
- Produces: `tag_and_publish_release($version)` — today's `--skip-docker` body (action.yml digest-pin check, floating tag move, `git push --tags`, `gh release create`), moved verbatim except for the `@all_tags`/`targets_for` call it no longer needs (see Step 3). No return value needed.
- `main(@args)` becomes: `parse_build_flags` → `validate_build_mode` → require `$version` (else die `"Usage: build.pl --build-only|--skip-docker <version>\n"`) → `validate_version_format($version)` → dispatch to one of the two subs above → `exit 0`.

- [ ] **Step 1: Write `build_only_release($version)`** in `scripts/build.pl`:
  - `if (not -f 'Dockerfile') { die "No Dockerfile found\n"; }` (moved here from `main`; `tag_and_publish_release` never needs a `Dockerfile`)
  - `run_or_die('docker buildx version >/dev/null');` then the existing `dockerhub_login_configured($docker_config)` preflight — both moved here verbatim from today's `unless ($skip_docker) { ... }` block
  - `run_or_die('git fetch --tags origin'); my @all_tags = split /\n/, capture_or_die('git tag --list');` then `my @targets = targets_for($version, @all_tags);` — moved here verbatim (this is the only place `targets_for`/`is_new_latest` is still needed)
  - the existing build loop, push loop, and post-push Docker Hub verification loop — moved here verbatim, unchanged
  - finally: `my $digest = docker_image_digest("jonasbn/github-action-spellcheck:$version"); say "Image digest for $version: $digest"; say "action.yml image reference: docker://jonasbn/github-action-spellcheck:$version\@$digest";`

- [ ] **Step 2: Write `tag_and_publish_release($version)`** in `scripts/build.pl`:
  - `if (not -e '/opt/homebrew/bin/gh') { die "No gh found\n"; }` and `if (not -f 'action.yml') { die "No action.yml found\n"; }` (moved here from `main`; `build_only_release` never touches `gh` or `action.yml`)
  - open/read `action.yml`, call `action_yml_image_version`, then the existing `if (not defined $image_version) { ... } if (not action_yml_image_pinned_by_digest($action_yml)) { ... }` pair — moved here verbatim from today's `if ($skip_docker) { ... }` branch
  - `run_or_die('git fetch --tags origin');` (keep this fetch for the floating-tag delete/recreate below; do **not** carry over `my @all_tags = ...` — this sub never calls `targets_for`, so that list is now dead code and must not be copied in)
  - the existing floating-tag delete/recreate block, `git push --tags`, and `gh release create` block — moved here verbatim, unchanged

- [ ] **Step 3: Rewrite `main`** in `scripts/build.pl`:

```perl
sub main {
    my (@args) = @_;
    my ($build_only, $skip_docker, @rest) = parse_build_flags(@args);
    validate_build_mode($build_only, $skip_docker);
    my ($version) = @rest;
    if (not $version) {
        die "Usage: build.pl --build-only|--skip-docker <version>\n";
    }
    validate_version_format($version);
    if ($build_only) {
        build_only_release($version);
    }
    else {
        tag_and_publish_release($version);
    }
    exit 0;
}
```

- [ ] **Step 4: Run `prove -v t/build.t`, confirm all assertions still pass (no regression in the Task 1/2 tests or the pre-existing ones)**

- [ ] **Step 5: Run `perlcritic scripts/build.pl`, confirm no new violations**

- [ ] **Step 6: Manual smoke-check the dispatcher without touching Docker/git/gh**, from the repo root:
  - `perl scripts/build.pl` → expect the "requires exactly one of --build-only or --skip-docker" die, not a crash
  - `perl scripts/build.pl --build-only --skip-docker 1.0.0` → expect the "choose exactly one" die
  - `perl scripts/build.pl --build-only` → expect the `Usage:` die (missing version), not a crash deeper in `build_only_release`
  - `perl scripts/build.pl --skip-docker not-a-version` → expect the existing `validate_version_format` "Usage build.pl" die
  - Confirm `perl -c scripts/build.pl` reports "syntax OK"

- [ ] **Step 7: Commit**

```bash
git add scripts/build.pl
git commit -m "Retire build.pl's no-flag default mode; split main into build_only_release/tag_and_publish_release (#439)"
```

---

### Task 4: Update release documentation for the two-phase flow

**Files:**

- Modify: `CLAUDE.md` (`## Releasing` section)
- Modify: `.claude/skills/release-prep/SKILL.md`

**Interfaces:**

- None (documentation only); describes the behavior Task 3 implements.

- [ ] **Step 1: Rewrite `CLAUDE.md`'s `## Releasing` section.** Keep the existing credentials sub-section and the wiki sub-section unchanged. Replace the single "After the PR merges, run `perl scripts/build.pl $VERSION`" bullet with the two-phase sequence:
  - If this release's Docker image content is unchanged from the currently-pinned one (e.g. a version-number-only release like `1.0.1`): run `perl scripts/build.pl --skip-docker $VERSION` directly — `action.yml` already has a valid digest-pinned reference.
  - If the Docker image is changing: first run `perl scripts/build.pl --build-only $VERSION` to build and push the image and print its digest; put that digest into `action.yml` in the normal release-prep PR; once that PR merges, run `perl scripts/build.pl --skip-docker $VERSION`.
  - Note that `build.pl` requires exactly one of `--build-only`/`--skip-docker`; there is no flagless mode.

- [ ] **Step 2: Rewrite `.claude/skills/release-prep/SKILL.md`.** It currently (steps 1–7) predates both `--skip-docker` (PR #441) and this change, and still describes a single flagless `perl scripts/build.pl $VERSION` invocation — update it to the same two-phase sequence as Step 1 above, keeping its existing numbered-steps style (version format, `action.yml`/`README.md` update instructions, PR-then-merge gate, then the correct `build.pl` invocation for each case).

- [ ] **Step 3: Run `pre-commit run --all-files`** (or at minimum `markdownlint 'CLAUDE.md' '.claude/skills/release-prep/SKILL.md'`), confirm it passes.

- [ ] **Step 4: Commit**

```bash
git add CLAUDE.md .claude/skills/release-prep/SKILL.md
git commit -m "Document the two-phase build-only/skip-docker release flow (#439)"
```

---

### Task 5: Update the wiki's `Releasing.md` flowchart (follow-up, separate repository)

This task is **not** in this repository — the wiki is a separate git repository (`git@github.com:rojopolis/spellcheck-github-actions.wiki.git`, documented in `CLAUDE.md`'s `### Wiki` section). It only needs doing once Task 3 has actually landed on `master`, and is independent of the PR this plan otherwise produces. Track it as a follow-up rather than blocking the main PR on it.

**Files:**

- Modify (in a separate clone of the wiki repo, not this working tree): `Releasing.md`

- [ ] **Step 1: Clone the wiki repo to a scratch directory** (`git clone git@github.com:rojopolis/spellcheck-github-actions.wiki.git`)
- [ ] **Step 2: Update `Releasing.md`'s Mermaid flowchart** to show the two-phase decision (`--build-only` then a PR then `--skip-docker`, vs. a straight `--skip-docker` when the image is unchanged) in place of whatever single-path flow it currently documents — read the existing chart first and preserve its node styling/labels where they still apply.
- [ ] **Step 3: Commit and push directly to the wiki repo's default branch** (the wiki has no PR/review flow)

---

## Self-Review

1. **Spec coverage:** `--build-only` (Task 3/Step 1), reuse of `--skip-docker`'s existing behavior unchanged (Task 3/Step 2), retiring the no-flag mode as a hard error (Task 1 + Task 3/Step 3), printing the digest (Task 2 + Task 3/Step 1), documentation of the new flow (Task 4), wiki flowchart (Task 5). All covered.
2. **Step scan:** every code step names an exact signature and either the exact body (die messages, the `main` dispatcher) or says "moved here verbatim from [known existing location]" rather than leaving the algorithm open. No "TBD"/"handle edge cases" language.
3. **Type consistency:** `parse_build_flags` returns `($build_only, $skip_docker, @rest)` everywhere it's referenced (Task 1 interfaces, Task 3 Step 3); `docker_image_digest`/`extract_digest_from_imagetools_output` names and return shapes match between Task 2's interfaces and Task 3's use of them.
4. **Review Focus:** all five items map to a test — both-flags and no-flags (Task 1 Step 4), unknown flag (Task 1 Step 1), indented-Digest-line (Task 2 Step 1), missing-version-after-valid-flag (Task 3 Step 6, as a manual smoke check since `main` itself isn't unit-tested anywhere in this file today).
5. **Proportion:** this plan is comparable in length to the change it describes (one new dispatcher, two extracted mode subs reusing existing code verbatim, two small pure helpers); no step reproduces a function body the signature/tests already determine, except the `main` dispatcher itself, which is short enough and exact enough (the design's one real decision point) to warrant being given verbatim.

Issue #443 (Perl style cleanup: single-quoting one string in `scripts/build.pl:219`, `Test::Fatal` conversion in `t/build.t`, and the judgment-level `JSON::PP`/subtest suggestions) is deliberately **not** part of this plan — it has no design decisions and will be implemented directly, outside this plan.
