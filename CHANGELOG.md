# Change Log for spellcheck-github-actions

## `1.0.2`, 2026-12-16, security release, update recommended

- Bumped the core component **PySpelling** from `2.14` to `2.14.1` via PR [#450](https://github.com/rojopolis/spellcheck-github-actions/pull/450). It fixes the HTML and XML filters, which dropped some text from the spellcheck. **This can make a passing workflow start failing:** for example, text following a `<script>` or `<style>` block inside the same element is now checked. See the [release notes for PySpelling 2.14.1](https://github.com/facelessuser/pyspelling/releases/tag/2.14.1).

- PySpelling `2.14.1` requires newer versions of two of its dependencies, which together with `bracex` address security advisories, mostly denial of service issues:
  - `soupsieve` `4.1` to `4.1.5`: [`GHSA-98qm-p6jx-5wj2`](https://github.com/facelessuser/soupsieve/security/advisories/GHSA-98qm-p6jx-5wj2) and [`GHSA-gcq2-p324-qj2v`](https://github.com/facelessuser/soupsieve/security/advisories/GHSA-gcq2-p324-qj2v) (high), [`GHSA-624v-2mmw-6jvq`](https://github.com/facelessuser/soupsieve/security/advisories/GHSA-624v-2mmw-6jvq) and [`GHSA-6c29-59v4-26r3`](https://github.com/facelessuser/soupsieve/security/advisories/GHSA-6c29-59v4-26r3) (medium), [`GHSA-3f94-v2f2-4x3g`](https://github.com/facelessuser/soupsieve/security/advisories/GHSA-3f94-v2f2-4x3g) and [`GHSA-crc3-r666-fwc8`](https://github.com/facelessuser/soupsieve/security/advisories/GHSA-crc3-r666-fwc8) (low).
  - `wcmatch` `11.2` to `13.0.1`: [`GHSA-5fhc-4v76-7q52`](https://github.com/facelessuser/wcmatch/security/advisories/GHSA-5fhc-4v76-7q52), [`GHSA-pr9p-wrrx-w388`](https://github.com/facelessuser/wcmatch/security/advisories/GHSA-pr9p-wrrx-w388) and [`GHSA-q36h-9cxh-6vvp`](https://github.com/facelessuser/wcmatch/security/advisories/GHSA-q36h-9cxh-6vvp) (medium). This is a major version bump; the `sources:` glob patterns tested matched the same files before and after.
  - `bracex` `3.2` to `3.3`: [`GHSA-pp9p-82pw-f8cj`](https://github.com/facelessuser/bracex/security/advisories/GHSA-pp9p-82pw-f8cj) (high).

- Docker image updated to Python 3.14.11-slim-trixie via PR [#447](https://github.com/rojopolis/spellcheck-github-actions/pull/447) from Dependabot, with the corresponding Dockerfile comment update in PR [#449](https://github.com/rojopolis/spellcheck-github-actions/pull/449). Python 3.14.11 includes security fixes, among them an update of the bundled `libexpat` to `2.11.0`, see the [Python 3.14.11 release notes](https://www.python.org/downloads/release/python-31411/).

- Repository maintenance, with no effect on users of the action: the repository's own spellcheck was fixed via pull requests [#448](https://github.com/rojopolis/spellcheck-github-actions/pull/448) and [#451](https://github.com/rojopolis/spellcheck-github-actions/pull/451), and the release script `scripts/build.pl` was split into a `--build-only` and a `--skip-docker` phase via pull requests [#441](https://github.com/rojopolis/spellcheck-github-actions/pull/441) and [#445](https://github.com/rojopolis/spellcheck-github-actions/pull/445).

## `1.0.1`, 2026-12-01, bug fix release, update recommended

- Pinned the Docker image referenced in `action.yml` by digest (`jonasbn/github-action-spellcheck:1.0.0@sha256:18d7bd36dc8c7dfa4108de91fd3d6af0710f92d40184e51bed3e18866909275a`), so tools like [GitHub Actions lockfiles](https://docs.github.com/en/actions/concepts/security/workflow-dependency-lockfiles) can verify the action's container image did not change between runs. The underlying image is unchanged from `1.0.0`. Reported by @martincostello via issue [#437](https://github.com/rojopolis/spellcheck-github-actions/issues/437).

## `1.0.0`, 2026-11-25, stability milestone release, update not required

- This release marks the action's inputs and behavior as stable: from `1.0.0` onward this project follows semantic versioning, and a breaking change to the action's inputs or behavior will bump the major version. There is no functional change to the action itself in this release.

- Hardened `scripts/build.pl`, the local script used to publish images to DockerHub (DockerHub publishing stays local/manual, since the maintainer has push-only, not admin, access to this repository and cannot add Actions secrets):
  - Every `docker`/`git`/`gh` command it runs now has its exit status checked explicitly, so a failure (e.g. a stale `docker login` session or a Docker Hub outage) now stops the release with a clear message instead of silently continuing.
  - The floating release tag is now derived from the version being released (`v0` for `0.x.x`, `v1` for `1.x.x`, and so on for future majors) instead of being hardcoded to `v0`. Each major's floating tag now moves independently, which is what makes it safe to backport a security fix to an older major after a newer major has already been released.
  - The `latest` Docker tag now only ever moves to the highest version released across all majors, so a backport to an older major can never regress `latest` to an older release.
  - Added a preflight check (Docker Hub credentials configured, Buildx available) before building, and a post-push check that each pushed tag is actually visible on Docker Hub, rather than trusting that a push which exited cleanly actually landed.

## `0.71.0`, 2026-11-25, feature release, update not required

- The action now validates that every wordlist file declared under `dictionary.wordlists` in the spellcheck config actually exists before running `pyspelling`. Previously a missing wordlist file surfaced as a raw Python traceback; it now fails with a clear message naming the missing file and the task. Addresses issue [#16](https://github.com/rojopolis/spellcheck-github-actions/issues/16), via PR [#429](https://github.com/rojopolis/spellcheck-github-actions/pull/429).

- The action now writes the spellcheck results as a markdown table to the GitHub Actions job summary (`GITHUB_STEP_SUMMARY`), similar to what lychee-action does for its own results, with per-file/context/issue rows and a pass/fail indicator. Requested by @royfrancis via issue [#285](https://github.com/rojopolis/spellcheck-github-actions/issues/285), implemented via PR [#430](https://github.com/rojopolis/spellcheck-github-actions/pull/430).

## `0.70.0`, 2026-11-22, security release, update recommended

- Bumped `soupsieve` from `3.0.4` to `4.1` to address [CVE-2026-126190](https://nvd.nist.gov/vuln/detail/CVE-2026-126190) (polynomial-time denial of service via the descendant combinator), via PR [#422](https://github.com/rojopolis/spellcheck-github-actions/pull/422) from Dependabot. This is a major version bump; the one documented `BREAK` in soupsieve `4.0` stops selectors from descending into `<template>` tags, which does not affect this repository, since the Markdown this action renders to HTML never produces `<template>` elements. Verified by building the image with `soupsieve` `4.1` and running this repository's own `spellcheck.yaml` pipeline (the `pyspelling.filters.html` `ignores` option, which depends on selector matching done by soupsieve) plus the Bats suite, with no new failures.

- Bumped the core component **PySpelling** from `2.13` to `2.14`. This release of PySpelling adds a new `--progress` command line option, which shows per file progress when `stderr` is a terminal, and a new `progress` callback for `spellcheck()` when PySpelling is used as a library. There are no breaking changes and no dropped Python versions. The action does not pass `--progress`, so its behavior is unchanged. See the [release notes for PySpelling 2.14](https://github.com/facelessuser/pyspelling/releases/tag/2.14).

- Docker image updated to Python 3.14.10-slim-trixie via PR [#423](https://github.com/rojopolis/spellcheck-github-actions/pull/423) from Dependabot, with the corresponding Dockerfile comment update in PR [#424](https://github.com/rojopolis/spellcheck-github-actions/pull/424).

- Bumped `docker/login-action` from `4.7.0` to `4.8.0` in the Docker build workflow via PR [#421](https://github.com/rojopolis/spellcheck-github-actions/pull/421) from Dependabot.

## `0.69.0`, 2026-11-03, maintenance release, update recommended

- Docker image updated to Python 3.14.9-slim-trixie via PR [#417](https://github.com/rojopolis/spellcheck-github-actions/pull/417) from Dependabot. Python 3.14.9 is an expedited security release that upgrades the bundled `pip` to `26.2.2` (including `certifi` `2026.10.19`) in response to the eMudhra / emSign CA certificate incident, see the [Python 3.14.9 release notes](https://www.python.org/downloads/release/python-3149/). Users of the prebuilt action are not affected in ordinary spellchecking; users who rebuild the image from the `Dockerfile` or run `pip` inside it are recommended to update.

- Bumped `docker/login-action` from `4.6.0` to `4.7.0` in the Docker build workflow via PR [#416](https://github.com/rojopolis/spellcheck-github-actions/pull/416) from Dependabot.

## `0.68.0`, 2026-10-24, maintenance release, update not required

- Refreshed transitive Python dependency pins via PR [#410](https://github.com/rojopolis/spellcheck-github-actions/pull/410): `beautifulsoup4` `4.12.3` to `4.15.0`, `Markdown` `3.8.1` to `3.11.2`, `lxml` `6.1.1` to `6.1.3`, `bracex` `3.0.1` to `3.2`, `wcmatch` `11.0` to `11.2`, `PyYAML` `6.0.2` to `6.0.3`, `six` `1.16.0` to `1.17.0`, and `webencodings` `0.5.1` to `0.6.1`. Also pulls in a new transitive dependency, `typing-extensions` `4.16.0`, now required by the newer `beautifulsoup4`. None of these are pinned in `requirements.in`, so this is the same refresh Dependabot would otherwise have produced piecemeal under its `lockfile-only` strategy.

- Bumped `pymdown-extensions` from `11.0.1` to `12.3` via PR [#411](https://github.com/rojopolis/spellcheck-github-actions/pull/411). This is a major version bump with a documented `BREAK` in `pymdown-extensions` `12.0`: `BetterEm`, `Tilde`, `Caret`, and `Mark` were rewritten with different nesting/escaping semantics. This repository's own pipeline configuration (`spellcheck.yaml`, `examples/markdown.yml`) only enables `pymdownx.superfences`, which is unaffected by that break and only gained new features across this range (a `reset` hook in `12.1`, `title_mode` in `12.2`/`12.3`). `pyspelling` itself does not depend on `pymdown-extensions`.

## `0.67.0`, 2026-10-24, maintenance release, update not required

- Docker image updated to Python 3.14.8-slim-trixie via PR [#406](https://github.com/rojopolis/spellcheck-github-actions/pull/406) from Dependabot.

- Bumped the core component **PySpelling** from `2.12.1` to `2.13` via PR [#407](https://github.com/rojopolis/spellcheck-github-actions/pull/407). This release of PySpelling adds support for Python 3.15, drops support for Python 3.9 and 3.10, and introduces a new `css_nostrict` option for the XML/HTML filter to allow more relaxed CSS rules given `soupsieve`'s new stricter defaults. This repository's own `pyspelling.filters.html` configuration (type selectors only) is unaffected, so the new option was not adopted. Pulls in `soupsieve` bumped from `2.9.2` to `3.0.4` transitively. See the [release notes for PySpelling 2.13](https://github.com/facelessuser/pyspelling/releases/tag/2.13).

## `0.66.0`, 2026-08-11, maintenance release, update not required

- Docker image updated to Python 3.14.7-slim-trixie via PR [#391](https://github.com/rojopolis/spellcheck-github-actions/pull/391) from Dependabot.

## `0.65.0`, 2026-08-08, security release, update recommended

- Bumped `lxml` from `5.4.0` to `6.1.1` to address [CVE-2026-41066](https://nvd.nist.gov/vuln/detail/CVE-2026-41066) (XXE via `iterparse()`/`ETCompatXMLParser` defaulting `resolve_entities=True`) and libxslt vulnerabilities [CVE-2025-7424](https://nvd.nist.gov/vuln/detail/CVE-2025-7424) and [CVE-2025-11731](https://nvd.nist.gov/vuln/detail/CVE-2025-11731), via PR [#388](https://github.com/rojopolis/spellcheck-github-actions/pull/388) from Dependabot.

- Bumped `pymdown-extensions` from `10.21.3` to `11.0.1` to address [CVE-2026-67422](https://nvd.nist.gov/vuln/detail/CVE-2026-67422) (ReDoS in the caret, tilde, betterem, and magiclink inline processors) and [CVE-2026-61632](https://nvd.nist.gov/vuln/detail/CVE-2026-61632) (path traversal in the `b64` extension).

- Bumped `soupsieve` from `2.6` to `2.9.2` to address [CVE-2026-49476](https://nvd.nist.gov/vuln/detail/CVE-2026-49476) (memory exhaustion via large comma-separated selector lists) and [CVE-2026-49477](https://nvd.nist.gov/vuln/detail/CVE-2026-49477) (ReDoS via the selector parser).

## 0.64.0, 2026-07-31, maintenance release, update not required

- Adopted `pip-compile` (pip-tools) for Python dependency management via PR [#380](https://github.com/rojopolis/spellcheck-github-actions/pull/380). `requirements.in` is now the source of truth for direct dependencies (`pyspelling`, `pymdown-extensions`); `requirements.txt` is generated from it rather than hand-maintained, so transitive pins can no longer silently fall out of sync the way `bracex` did in issue [#378](https://github.com/rojopolis/spellcheck-github-actions/issues/378).

  - `backrefs` and `zipp` are dropped from `requirements.txt`. Neither is part of the resolved dependency graph for `pyspelling` + `pymdown-extensions` on the Python version this image ships (verified against each package's own declared metadata and the installed package list in the built image) — they were stale manual pins, not active dependencies. In particular, `zipp` was originally pinned in PR [#204](https://github.com/rojopolis/spellcheck-github-actions/pull/204) to patch [CVE-2024-5569](https://github.com/advisories/GHSA-jfmj-5v4g-7637); that dependency chain (`pyspelling` → `importlib-metadata` → `zipp`) no longer exists, so removing the pin does not reintroduce the vulnerability — the package simply isn't installed, pinned or not.

  - `.github/dependabot.yml`'s pip ecosystem entry already set `versioning-strategy: lockfile-only`, which expects exactly this `requirements.in`/`requirements.txt` split; this change makes that existing setting apply as intended.

## 0.63.1, 2026-07-30, bug fix release, update recommended

- Fixed `sources` glob patterns that combine brace expansion with the `SPLIT`/`GLOBSTAR` flags (e.g. `**/*.{c,h}|!build/**`) silently matching zero files and causing the action to fail with `RuntimeError: None of the source targets from the configuration match any files`. The pinned `bracex` dependency (`2.5.post1`) predated the version `wcmatch` requires for correct parsing of such patterns; bumped to `3.0.1` via PR [#379](https://github.com/rojopolis/spellcheck-github-actions/pull/379). Addresses issue [#378](https://github.com/rojopolis/spellcheck-github-actions/issues/378), reported by @arkq.

## 0.63.0, 2026-07-01, maintenance release, update not required

- Docker based image updated for Python 3.14.6 slim trixie via PR [#364](https://github.com/rojopolis/spellcheck-github-actions/pull/364) from Dependabot.

## 0.62.0, 2026-06-19, security release, update recommended

- Bumped `lxml` from 5.3.0 to 5.4.0 to address known CVEs via PR [#357](https://github.com/rojopolis/spellcheck-github-actions/pull/357).

- Bumped `pymdown-extensions` to patched version 10.21.3 via PR [#358](https://github.com/rojopolis/spellcheck-github-actions/pull/358).

- Bumped `Markdown` from 3.7 to 3.8.1 to patched version via PR [#359](https://github.com/rojopolis/spellcheck-github-actions/pull/359).

- Cleaned up GitHub Actions workflows using `zizmor` and removed ratchet annotations via PR [#355](https://github.com/rojopolis/spellcheck-github-actions/pull/355) and PR [#356](https://github.com/rojopolis/spellcheck-github-actions/pull/356).

- Clarified examples in README.

## 0.61.0, 2026-06-14, minor feature release, update not required

- Docker based image updated for Python 3.14.5 slim trixie via PR [#344](https://github.com/rojopolis/spellcheck-github-actions/pull/344) from Dependabot.

## 0.60, 2026-03-14, minor feature release, update not required

- Docker based image updated for Python 3.14.3 slim trixie via PR [#325](https://github.com/rojopolis/spellcheck-github-actions/pull/325) from Dependabot.

- Cleaned up the error messaging, to address issue [#328](https://github.com/rojopolis/spellcheck-github-actions/issues/328) from @akohout-hai, the error message is now more correct, but not improved in general

## 0.59.0, 2026-03-02, feature release, update recommended

- Improvements have been added to the docker entrypoint, based on a PR from @akohout-hai which fixes an issue with handling of spaces in files names and directories, see PR [#322](https://github.com/rojopolis/spellcheck-github-actions/pull/322) for details. This is his first contribution to the project and I want to thank him for his contribution, which is highly appreciated.

- Docker based image updated to Python 3.14.3 slim trixie via PR [#320](https://github.com/rojopolis/spellcheck-github-actions/pull/320) from Dependabot.

## 0.58.0, 2026-01-20, security release, update not required

- A minor security issue in the dependency: pymdown-extensions, which is used by the core component PySpelling
  - https://github.com/advisories/GHSA-r6h4-mm7h-8pmq
  - Original issue: https://github.com/facelessuser/pymdown-extensions/issues/2716

## 0.57.0, 2026-01-14, maintenance release, update not required

- Docker based image updated to Python 3.14.2 slim trixie via PR [#310](https://github.com/rojopolis/spellcheck-github-actions/pull/310) from Dependabot. The version is the same, the image has had updates.

## 0.56.0, 2025-12-27, feature and maintenance release, update not required

- Support for Portuguese (Portugal and Brazil) for both Hunspell and Aspell, requested by: @mdiazgoncalves via issue [#298](https://github.com/rojopolis/spellcheck-github-actions/issues/298)
- Docker image updated to Python 3.14.2 trixie slim [Release notes for Python 3.14.2](https://docs.python.org/release/3.14.2/whatsnew/changelog.html)

## 0.55.0, 2025-11-27, maintenance release, update not required

- Via an issue [#293](https://github.com/rojopolis/spellcheck-github-actions/issues/293) from @shoverbj, an update to the core component **PySpelling** from version 2.12.0 to version `2.12.1` was made, this allows for use of large dictionaries with Aspell

## 0.54.0, 2025-11-05, feature release, update not required

- PySpelling the core component has been updated to version 2.12.0, which introduces support for maximum available cores. The feature is described in the [release notes for PySpelling 2.12.0](https://github.com/facelessuser/pyspelling/releases/tag/2.12.0). See the [documentation for PySpelling](https://facelessuser.github.io/pyspelling/configuration/).

- The flag was introduced with [release 2.10 of PySpelling](https://github.com/facelessuser/pyspelling/releases/tag/2.10.0), which was adopted in release 0.36.0 of this action.

## 0.53.0, 2025-10-25, maintenance release, update not required

- Docker image updated to Python 3.14.0 trixie slim [Release notes for Python 3.14.0](https://docs.python.org/release/3.14.0/whatsnew/changelog.html), this originated from the PR mentioned below, however updated to Trixie from Bookworm and as always the slim variant is used

- Bumped the requirement for cython to `3.0.11` or above, addressing a build issue with lxml, located when testing the PR : [#274](https://github.com/rojopolis/spellcheck-github-actions/pull/274) from @dependabot, the above update of Python

- In general the Docker build file had a few updates since the above changes required some tweaking of the Dockerfile
  - Order of installation of dependencies adjusted to ensure that lxml can build correctly
  - Installation of:
    - build-essential
    - pkg-config
    - libxml2-dev
    - libxslt1-dev
    - zlib1g-dev

## 0.52.0, 2025-09-10, feature release, update not required

- With version 2.11 of **PySpelling** a new command line option `--skip-dict-compile` is introduced to **PySpelling**  and is adopted by this action. This will skip the dictionary compiling step if the dictionary already exists. Changes to a custom dictionary will be ignored., see the [release notes for PySpelling](https://github.com/facelessuser/pyspelling/releases/tag/2.11). Do see the updated documentation for details.

  - The feature can be enabled by setting the input parameter `skip_dict_compile` to `true`, the default is `false`, meaning that the dictionary will be compiled on each run of the action.
  - This can save time if you have a large custom dictionary that does not change often.

- Docker image updated to Python 3.13.7 bookworm slim [Release notes for Python 3.13.7](https://docs.python.org/release/3.13.7/whatsnew/changelog.html)

## 0.51.0, 2025-06-20, maintenance release, update not required

- Docker image updated to Python 3.13.5 slim via PR [#249](https://github.com/rojopolis/spellcheck-github-actions/pull/249) from Dependabot. [Release notes for Python 3.13.5](https://docs.python.org/release/3.13.5/whatsnew/changelog.html)

## 0.50.0, 2025-06-16, maintenance release, update not required

- Docker image updated to Python 3.13.4 slim via PR [#246](https://github.com/rojopolis/spellcheck-github-actions/pull/246) from Dependabot. [Release notes for Python 3.13.4](https://docs.python.org/release/3.13.4/whatsnew/changelog.html)

## 0.49.0, 2025-05-22, feature release, update not required

- Support for Italian as requested by: Stefan Oderbolz (@metaodi) via issue [#241](https://github.com/rojopolis/spellcheck-github-actions/issues/241), the support is both for `aspell` and `hunspell`

- Docker image updated to Python 3.13.3 slim via PR [#238](https://github.com/rojopolis/spellcheck-github-actions/pull/238) from Dependabot. [Release notes for Python 3.13.3](https://docs.python.org/release/3.13.3/whatsnew/changelog.html)

- `pymdown-extensions`  have been updated to: `10.15.0` hopefully addressing the issue outlined in issue [#233](https://github.com/rojopolis/spellcheck-github-actions/issues/233) from: Micha Hobert (@Isengo1989). @facelessuser made the release of the dependency and I have included it in this release

## 0.48.0, 2025-04-01, feature release, update not required

- Support for `hunspell` via PR [#224](https://github.com/rojopolis/spellcheck-github-actions/pull/224) from @funkill

  These opens up for use of `hunspell` instead of the default: `aspell`. The following languages are supported:

  - English
  - German
  - Spanish
  - French
  - Russian
  - Ukranian

  And the `aspell` language support has been extended with:

  - Russian
  - Ukranian

  So the two spell checkers are aligned.

- The action now emits more information on what versions of tools it is using thanks to PR [#234](https://github.com/rojopolis/spellcheck-github-actions/pull/234) from @brooke-hamilton

  The tools are:

  - `aspell`
  - `hunspell`
  - `pyspelling`

- One step closer to full Docker image build automation via PR [#218](https://github.com/rojopolis/spellcheck-github-actions/pull/218) from @shyim.

  This means that the PR [#108](https://github.com/rojopolis/spellcheck-github-actions/pull/108) from @sxd was closed - the contribution from @sxd was highly appreciated since it helped to understand the problem area and the solution.

  PR [#218](https://github.com/rojopolis/spellcheck-github-actions/pull/218) addresses issue: [#193](https://github.com/rojopolis/spellcheck-github-actions/issues/193), which was a request for `arm64` support. Issue [#80](https://github.com/rojopolis/spellcheck-github-actions/issues/80) is still open and will not be closed until we have a fully automated build process for the Docker image.

## 0.47.0, 2025-02-11, maintenance release, update not required

- Docker image updated to Python 3.13.2 slim via PR [#228](https://github.com/rojopolis/spellcheck-github-actions/pull/228) from Dependabot. [Release notes for Python 3.13.2](https://docs.python.org/release/3.13.2/whatsnew/changelog.html)

## 0.46.0, 2025-01-07, maintenance release, update not required

- Docker image updated to Python 3.13.1 slim via PR [#225](https://github.com/rojopolis/spellcheck-github-actions/pull/225) from Dependabot. [Release notes for Python 3.13.1](https://docs.python.org/release/3.13.1/whatsnew/changelog.html)

## 0.45.0, 2024-11-05, maintenance release, update not required

- Docker base image updated from `python:3.13.0-slim-bullseye` to `python:3.13.0-slim-bookworm`. Which should
  give us some time in to live, end of life take into consideration:

  - https://endoflife.date/debian

## 0.44.0, 2024-10-25, maintenance release, update not required

- Docker image updated to Python 3.13.0 slim via PR [#217](https://github.com/rojopolis/spellcheck-github-actions/pull/217) from Dependabot. [Release notes for Python 3.13.0](https://docs.python.org/release/3.13.0/whatsnew/changelog.html)

- Since lxml was not building I bumped to the latest release 5.3.0. In in relation to that, so I while I was at it I went through the dependencies and updated the ones possible using a PySpelling build as the baseline. The following dependencies were updated:

- beautifulsoup4 bumped from version 4.12.2 to 4.12.3, see [release notes](https://git.launchpad.net/beautifulsoup/tree/CHANGELOG)
- lxml bumped from version 4.9.3 to 5.3.0, see [release notes](https://github.com/lxml/lxml/blob/master/CHANGES.txt)
- Markdown bumped from version 3.4.4 to 3.7, see [release notes](https://python-markdown.github.io/changelog/#37-2024-08-16)
- pymdown-extensions bumped from version 10.4 to 10.11.2, see [release notes](https://github.com/facelessuser/pymdown-extensions/releases/tag/10.11.2)
- PyYAML bumped from version 6.0.1 to 6.0.2, see [release notes](https://github.com/yaml/pyyaml/blob/main/CHANGES)
- soupsieve bumped from version 2.5 to 2.6, see [release notes](https://github.com/facelessuser/soupsieve/releases/tag/2.6)

## 0.43.1, 2024-10-17, bug fix release, update recommended

- This is an attempt at addressing the conflict between using the PySpelling `--source` parameter and the `sources` parameter in the PySpelling configuration file introduced by this action. With the recommendation of using the GitHub Action: [tj-actions/changed-files](https://github.com/marketplace/actions/changed-files), the use of the `--source` flag was adopted, but this bypasses the filtering mechanism, which can be enabled in the configuration file. The update recommendation is due to the fact that you might experience unwanted behaviour if your `sources` contain negated file patterns. The patch enables application of the configured filter to the source parameters, so the action can be used with the `--source` parameter and the `sources` configuration parameter in combination.

  - Issue [#213](https://github.com/rojopolis/spellcheck-github-actions/issues/213)

## 0.43.0, 2024-10-08, maintenance release, update not required

- Docker image updated to Python 3.12.7 slim via PR [#215](https://github.com/rojopolis/spellcheck-github-actions/pull/215) from Dependabot. [Release notes for Python 3.12.7](https://docs.python.org/release/3.12.7/whatsnew/changelog.html)

## 0.42.0, 2024-09-22, maintenance release, update not required

- Docker image updated to Python 3.12.6 slim via PR [#212](https://github.com/rojopolis/spellcheck-github-actions/pull/212) from Dependabot. [Release notes for Python 3.12.6](https://docs.python.org/release/3.12.6/whatsnew/changelog.html)

## 0.41.0, 2024-08-12, maintenance release, update not required

- Docker image updated to Python 3.12.5 slim via PR [#210](https://github.com/rojopolis/spellcheck-github-actions/pull/210) from Dependabot. [Release notes for Python 3.12.5](https://docs.python.org/release/3.12.5/whatsnew/changelog.html)

## 0.40.0, 2024-07-18, maintenance release, update recommended

- Minor error in the previous release, re-releasing as `0.40.0` see changes from `0.39.0` below

## 0.39.0, 2024-07-17, maintenance release, update recommended

- PR from @snyk-bot [#204](https://github.com/rojopolis/spellcheck-github-actions/pull/204) this updates the indirect Python dependency `zipp` from version `3.15.0` to `3.19.1`
  The dependency has a security flaw, please see below references.

  Do note `zipp` is not a direct dependency, but it is a dependency of `importlib-metadata`, which is a dependency of `pyspelling`, which is the core component of this action.

  By indicating is as a direct dependency of version 3.19.1, we can ensure that the action is not vulnerable, even though the vulnerability might not directly exploitable in the context of this action.

  References:
  - [Snyk description of issue](https://security.snyk.io/package/pip/zipp/3.15.0)
  - [GitHub Security Advisory](https://github.com/advisories/GHSA-jfmj-5v4g-7637)
  - [CVE-2024-5569](https://github.com/advisories/GHSA-jfmj-5v4g-7637)
  - [Release notes for zipp 3.19.1](https://pypi.org/project/zipp/3.19.1/)

## 0.38.0, 2024-06-13, maintenance release, update not required

- Docker image updated to Python 3.12.4 slim via PR [#202](https://github.com/rojopolis/spellcheck-github-actions/pull/202) from Dependabot. [Release notes for Python 3.12.4](https://docs.python.org/release/3.12.4/whatsnew/changelog.html)

## 0.37.0, 2024-06-01, maintenance release, update not required

- Docker image updated to Python 3.12.3 slim via PR [#199](https://github.com/rojopolis/spellcheck-github-actions/pull/199) from Dependabot. [Release notes for Python 3.12.3](https://docs.python.org/release/3.12.3/whatsnew/changelog.html)

- Docker image updated to Python 3.12.2 slim via PR [#197](https://github.com/rojopolis/spellcheck-github-actions/pull/197) from Dependabot. [Release notes for Python 3.12.2](https://docs.python.org/release/3.12.2/whatsnew/changelog.html)

## 0.36.0, 2024-02-06, feature release, update not required

- With version 2.10 of **PySpelling** the action now supports the configuration of running jobs in parallel, see the [documentation for PySpelling](https://facelessuser.github.io/pyspelling/configuration/)

- Docker image updated to Python 3.12.1 slim via PR [#191](https://github.com/rojopolis/spellcheck-github-actions/pull/191) from Dependabot. [Release notes for Python 3.12.1](https://docs.python.org/release/3.12.1/whatsnew/changelog.html)

## 0.35.0, 2023-11-16, maintenance release, update not required

- Docker image updated to Python 3.12.0 slim via PR [#177](https://github.com/rojopolis/spellcheck-github-actions/pull/177) from Snyk. [Release notes for Python 3.12.0](https://docs.python.org/release/3.12.0/whatsnew/changelog.html)

Bumping to Python 3.12.0 slim, introduced a number of dependency updates, not all were required, but I have decided to update quite a few, since the Docker image is rebuilt anyway.

- backrefs bumped from version 5.0.1 to 5.6.0, see [release notes](https://github.com/facelessuser/backrefs/releases/tag/5.6)
- beautifulsoup4 bumped from version 4.9.3 to 4.12.2, see [release notes](https://git.launchpad.net/beautifulsoup/tree/CHANGELOG)
- lxml bumped from version 4.9.2 to 4.9.3, see [release notes](https://github.com/lxml/lxml/blob/master/CHANGES.txt)
- Markdown bumped from version 3.3.4 to 3.4.4, see [release notes](https://python-markdown.github.io/changelog/#344-2023-07-25)
- pymdown-extensions bumped from version 10.0.1 to 10.4, see [release notes](https://github.com/facelessuser/pymdown-extensions/releases/tag/10.4)
- PyYAML bumped from version 5.4.1 to 6.0.1, see [release notes](https://github.com/yaml/pyyaml/blob/main/CHANGES)
- soupsieve bumped from version 2.2.1 to 2.5, see [release notes](https://github.com/facelessuser/soupsieve/releases/tag/2.5)

## 0.34.0, 2023-09-29, maintenance release, update not required

- Bumped the core component PySpelling to version 2.9, together with wcmatch, bumped to version 2.5, all via PR [#174](https://github.com/rojopolis/spellcheck-github-actions/pull/170) bu @jonasbn

- Docker image updated to Python 3.11.5 slim via PR [#170](https://github.com/rojopolis/spellcheck-github-actions/pull/170) from Snyk. [Release notes for Python 3.11.5](https://docs.python.org/release/3.11.5/whatsnew/changelog.html)

- Added constraint for `requirements.txt` since one of the dependencies does not support Cython version 3.

I found two guides to fixing the problem:

- ["Getting requirements to build wheel did not run successfully for sap aicore"](https://answers.sap.com/questions/13931156/getting-requirements-to-build-wheel-did-not-run-su.html)
- ["Getting requirements to build wheel did not run successfully exit code: 1"](https://discuss.python.org/t/getting-requirements-to-build-wheel-did-not-run-successfully-exit-code-1/30365)

They state somewhat the same and I have applied a fix via PR [#172](https://github.com/rojopolis/spellcheck-github-actions/pull/172) now the Docker image can build again

## 0.33.1, 2023-07-13, bug fix release, update not required

- An update is recommended if you are using the `output_file` parameter, since the output file handling was shielding the propagation of the status of the actual spellcheck.

  The issue was observed in [#166](https://github.com/rojopolis/spellcheck-github-actions/issues/166) reported by @nlhomme, where the action was reporting success, even though the spellcheck was failing.

  The bug information was lifted into a new issue [#167](https://github.com/rojopolis/spellcheck-github-actions/issues/167) and was addressed in PR [#168](https://github.com/rojopolis/spellcheck-github-actions/pull/168) by @jonasbn

## 0.33.0, 2023-06-16, maintenance release, update not required

- Docker image updated to Python 3.11.4 slim via PR [#164](https://github.com/rojopolis/spellcheck-github-actions/pull/164) from Snyk. [Release notes for Python 3.11.4](https://docs.python.org/release/3.11.4/whatsnew/changelog.html)

## 0.32.0, 2023-05-18, security patch release, update recommended

- @dependabot raised [an alert](https://github.com/rojopolis/spellcheck-github-actions/security/dependabot/3) for the used dependency: [pymdown-extensions](https://github.com/facelessuser/pymdown-extensions). The vulnerability is labelled as [CVE-2023-32309](https://nvd.nist.gov/vuln/detail/CVE-2023-32309). The issue has been present in [pymdown-extensions](https://github.com/facelessuser/pymdown-extensions) since version [1.5.0](https://github.com/facelessuser/pymdown-extensions/releases/tag/1.5.0) and is patched in version [10.0](https://github.com/facelessuser/pymdown-extensions/releases/tag/10.0).

- Snyk has provided a patch via PR [#158](https://github.com/rojopolis/spellcheck-github-actions/pull/158), which has been tested and no regressions has been observed, even with a version leap for [pymdown-extensions](https://github.com/facelessuser/pymdown-extensions). from version [8.2](https://github.com/facelessuser/pymdown-extensions/releases/tag/8.2) to [10.0](https://github.com/facelessuser/pymdown-extensions/releases/tag/10.0). The GitHub Action has been updated to use the patched version, even though there are no direct use of the vulnerable code in the action, but we do not want to be the source of a vulnerability.

- [pymdown-extensions](https://github.com/facelessuser/pymdown-extensions) was increased to version [10.0.1](https://github.com/facelessuser/pymdown-extensions/releases/tag/10.0.1), since a bug fix was released to follow up on the security patch.

## 0.31.0, 2023-05-16, maintenance release, update not required

- Docker image updated to Python 3.11.3 slim via PR [#152](https://github.com/rojopolis/spellcheck-github-actions/pull/152) from @dependabot. [Release notes for Python 3.11.3](https://docs.python.org/release/3.11.3/whatsnew/changelog.html)

## 0.30.0, 2023-02-20, maintenance release, update not required

- PySpelling updated from version 2.8.1 to 2.8.2, including several fixes
  - FIX: Ensure that Aspell actually uses the encoding passed to it for dictionaries.
  - FIX: Use a disallow list for problematic or unsupported arguments to the underlying spell checker instead of using a more restrictive allow list.
  - FIX: Fix logic bug in JavaScript filter.
- Lifted from  the [release notes for PySpelling](https://github.com/facelessuser/pyspelling/releases/tag/2.8.2)

- Docker image updated to Python 3.11.2 slim via PR [#142](https://github.com/rojopolis/spellcheck-github-actions/pull/142) from @dependabot. [Release notes for Python 3.11.2](https://docs.python.org/release/3.11.2/whatsnew/changelog.html)

## 0.29.0, 2022-12-29, maintenance release, update not required

- Docker image updated to Python 3.11.1 slim via PR [#139](https://github.com/rojopolis/spellcheck-github-actions/pull/139) from @dependabot. [Release notes for Python 3.11.1](https://docs.python.org/release/3.11.1/whatsnew/changelog.html)

- [lxml](https://pypi.org/project/lxml/) bumped to version 4.9.1 from 4.9.1 to get the build to work, without jumping through too many hoops. We prefer relying on wheel instead of building from source, since `lxml` can become quite a time sink

## 0.28.0, 2022-11-16, maintenance release, update not required

- Docker image updated to Python 3.10.8 slim via PR [#129](https://github.com/rojopolis/spellcheck-github-actions/pull/129) from @snyk-bot. [Release notes for Python 3.10.8](https://docs.python.org/release/3.10.8/whatsnew/changelog.html)

## 0.27.0, 2022-09-09, feature release, update not required

- Support for default PySpelling configuration files via PR [#116](https://github.com/rojopolis/spellcheck-github-actions/pull/116) from @proffalken

- Docker image updated to Python 3.10.6 slim via PR [#117](https://github.com/rojopolis/spellcheck-github-actions/pull/117) from @dependabot. [Release notes for Python 3.10.6](https://docs.python.org/release/3.10.6/whatsnew/changelog.html#python-3-10-6-final)

## 0.26.0, 2022-08-04, maintenance release, update recommended

- The core component PySpelling has been updated from version 2.7.3 to version 2.8.1, see the [release history for PySpelling](https://github.com/facelessuser/pyspelling/releases)

## 0.25.0, 2022-07-08, maintenance release, update recommended

- `lxml` requirement bumped from version 4.6.5 to 4.9.1 addressing a security issue [SNYK-PYTHON-LXML-2940874](https://security.snyk.io/vuln/SNYK-PYTHON-LXML-2940874) / [CVE-2022-2309](https://www.cve.org/CVERecord?id=CVE-2022-2309) / [CWE-476](https://cwe.mitre.org/data/definitions/476.html) via PR [#104](https://github.com/rojopolis/spellcheck-github-actions/pull/104) from @snyk-bot

- Docker image updated to Python 3.10.5 slim from 3.10.4 slim via PR [#102](https://github.com/rojopolis/spellcheck-github-actions/pull/102) from @dependabot. [Release notes for Python 3.10.5](https://docs.python.org/release/3.10.5/whatsnew/changelog.html#python-3-10-5-final)

## 0.24.0, 2022-05-17, feature release, update not required

- @riccardoporreca created issue [#68](https://github.com/rojopolis/spellcheck-github-actions/issues/68) requested the ability to create an output artifact.

  With release 0.24.0 this is now available.

  The action configuration has to have the `output_file` parameter specified, which is a new optional parameter.

  ```yaml
  name: Spellcheck Action

  on:
    workflow_dispatch:
    push:

  jobs:
    build:
      name: Spellcheck
      runs-on: ubuntu-latest
      steps:

      - uses: actions/checkout@v3

      - uses: rojopolis/spellcheck-github-actions@0.24.0
        name: Spellcheck (no output file)
        with:
          source_files: README.md CHANGELOG.md

      - uses: rojopolis/spellcheck-github-actions@0.24.0
        name: Spellcheck (with output file)
        with:
          source_files: README.md CHANGELOG.md
          task_name: Markdown
          output_file: spellcheck-output.txt

      - uses: actions/upload-artifact@v3
        name: Archive spellcheck output output
        with:
          name: Spellcheck artifact
          path: spellcheck-output.txt
  ```

  This introduces the use of the `upload-artifact@v3` action.

  The generated artifact can be downloaded via GitHub UI/API, please consult the documentation for details and pointers.

  Thanks to @riccardoporreca for his suggestion.

## 0.23.2, 2022-05-05, bug fix release, update not required

- Minor issue in release 0.23.1, the action was not adjusted to the latest release

## 0.23.1, 2022-05-05, bug fix release, update not required

- Addressing issue [#84](https://github.com/rojopolis/spellcheck-github-actions/issues/84) via PR [#90](https://github.com/rojopolis/spellcheck-github-actions/pull/90) from @jonasbn. With the introduction of use of optional quotes, do note the limitations outlined in the [documentation](https://github.com/rojopolis/spellcheck-github-actions#specifying-sources-files-to-check) - thanks to @xsaero00 for the bug report

## 0.23.0, 2022-04-09, feature release, update not required

- Support for the French language. Support requested by @gcattan via issue [#87](https://github.com/rojopolis/spellcheck-github-actions/issue/87)

- Docker image updated to Python 3.10.4 slim via PR [#86](https://github.com/rojopolis/spellcheck-github-actions/pull/86) from @dependabot. [Release notes for Python 3.10.4](https://docs.python.org/release/3.10.4/whatsnew/changelog.html#python-3-10-4-final)

- Docker image updated to Python 3.10.3 slim via PR [#85](https://github.com/rojopolis/spellcheck-github-actions/pull/85) from @dependabot. [Release notes for Python 3.10.3](https://docs.python.org/release/3.10.3/whatsnew/changelog.html#python-3-10-3-final)

## 0.22.1, 2022-02-23, bug fix release, update recommended

- Testing the new Spanish support feature more thoroughly, demonstrated that the Docker build process was broken and only English worked

  - I addressed issue [#57](https://github.com/rojopolis/spellcheck-github-actions/issues/57), which demonstrated an issue with the Docker build, the issue is no longer relevant with the simplification of the Docker build via PR: [#82](https://github.com/rojopolis/spellcheck-github-actions/pull/82) by me (@jonasbn)

## 0.22.0, 2022-02-21, feature release, update not required

- Support for the Spanish language. Support requested and implemented by @electrocucaracha via PR [#81](https://github.com/rojopolis/spellcheck-github-actions/pull/81)

## 0.21.1, 2022-01-25, bug fix release, update required

- Release 0.21.0 was build and uploaded from the wrong architecture. This release addressed this issue ([#79](https://github.com/rojopolis/spellcheck-github-actions/issues/79)), thanks @chrispat for reporting

## 0.21.0, 2022-01-24, maintenance release, update not required

- Docker image updated to Python 3.10.2 slim via PR [#78](https://github.com/rojopolis/spellcheck-github-actions/pull/78) from @dependabot

## 0.20.0, 2021-12-21, bug fix release, update recommended

- Made the version specified in the `action.yml` follow the version indicated in the repository. Apparently we where pointing to `latest`, which is good _when_ and _if_ we are backwards compatible and yes we are still in _alpha_ expressed semantically by the version numbers starting with `0` as in `0.20.0`. This would however allow for us to release breaking changes, without breaking a lot of workflows, which would fetch the _latest_ Docker image, which can be either _unstable_ or a major release

## 0.19.0, 2021-12-18, security release, update recommended

- Requirement [lxml](https://pypi.org/project/lxml/) updated from 4.6.3 to 4.6.5 via PR [#71](https://github.com/rojopolis/spellcheck-github-actions/pull/71) from @snyk-bot. This addresses a security, cross-site scripting vulnerability (XSS) in the [lxml](https://pypi.org/project/lxml/) library, see [SNYK-PYTHON-LXML-2316995](https://security.snyk.io/vuln/SNYK-PYTHON-LXML-2316995)

From the [release notes for lxml 4.6.5](https://pypi.org/project/lxml/4.6.5/):

> A vulnerability (GHSL-2021-1038) in the HTML cleaner allowed sneaking script content through SVG images.
> A vulnerability (GHSL-2021-1037) in the HTML cleaner allowed sneaking script content through CSS imports and other crafted constructs.

- Docker image updated to Python 3.10.1 slim via PR [#70](https://github.com/rojopolis/spellcheck-github-actions/pull/70) from @dependabot

## 0.18.0, 2021-10-31 feature release, update not required

- This release introduces an enhancement or new feature if your will, implemented by @riccardoporreca via PR [#67](https://github.com/rojopolis/spellcheck-github-actions/pull/67). The enhancement takes advantage of the ability to [make annotations on actions](https://docs.github.com/en/actions/learn-github-actions/workflow-commands-for-github-actions#setting-an-error-message), so you can from the action overview see an annotation indicating the error by the emitted error message from the action

## 0.17.0, 2021-10-14 maintenance release, update not required

- Docker image updated to Python 3.9.7 slim via PR [#62](https://github.com/rojopolis/spellcheck-github-actions/pull/62) and again to Python 3.10.0 slim via PR [#64](https://github.com/rojopolis/spellcheck-github-actions/pull/64) both from dependabot

## 0.16.0 2021-08-15 bug fix release, update recommended

Experienced an issue with the new multi-stage Docker build, where `aspell` _disappears_.

This release implements a _hack_ to make use that it is present, by reinstalling it :-/

REF: PR [#56](https://github.com/rojopolis/spellcheck-github-actions/pull/56) addressing issue [#55](https://github.com/rojopolis/spellcheck-github-actions/issues/55)

The issue in the Docker build is patched, but is still present, see issue [#57](https://github.com/rojopolis/spellcheck-github-actions/issues/57)

## 0.15.0 2021-08-15 maintenance release, update not required

WARNING! This release is not working, please use release 0.16.0

Issue [#53](https://github.com/rojopolis/spellcheck-github-actions/issues/53) describes an issue with ignoring Markdown regions with code fences. This was an issue in `pyspelling`, which is the core component in this action. Luckily @facelessuser, the maintainer of `pyspelling` was to [fix it](https://github.com/facelessuser/pyspelling/pull/144). So the requirement for `pyspelling` was bumped from 2.6.1 to 2.7.3

Thanks to @supernovae and @facelessuser

This however demonstrated that several of the dependencies was not up to date.

The following dependencies have been updated:

- [backrefs](https://pypi.org/project/backrefs/) updated from 4.5 to 5.0.1
- [bracex](https://pypi.org/project/bracex/) updated from 2.0.1 to 2.1.1
- [lxml](https://pypi.org/project/lxml/) updated from 4.6.0 to 4.6.3
- [Markdown](https://pypi.org/project/Markdown/) updated from 3.3.1 to 3.3.4
- [pymdown-extensions](https://pypi.org/project/pymdown-extensions/) updated from 8.1 to 8.2
- [pyspelling](https://pypi.org/project/pyspelling/) updated from 2.6.1 to 2.7.3
- [PyYAML](https://pypi.org/project/PyYAML/) updated from 5.3.1 to 5.4.1
- [six](https://pypi.org/project/six/) updated from 1.15.0 to 1.16.0
- [soupsieve](https://pypi.org/project/soupsieve/) updated from 2.0.1 to 2.2.1
- [wcmatch](https://pypi.org/project/wcmatch/) updated from 7.1 to 8.2

Additionally some work has been done in regard to the Docker build, so it is possible to specify new languages, using multi-stage build, see PR [#39](https://github.com/rojopolis/spellcheck-github-actions/pull/39) addressing issue: [#13](https://github.com/rojopolis/spellcheck-github-actions/issues/13)

Please see [the Wiki](https://github.com/rojopolis/spellcheck-github-actions/wiki/Development) for details.

Thanks to @aSemy and @edumco

- Thanks to @PeterPetrik for correction to command line example in README

- Docker image updated to Python 3.9.6 slim via PR [#51](https://github.com/rojopolis/spellcheck-github-actions/pull/51) from @dependabot

## 0.14.0 2021-05-13 maintenance release, update not required

- Docker image updated to Python 3.9.5 slim via PR [#48](https://github.com/rojopolis/spellcheck-github-actions/pull/48) from @dependabot

## 0.13.0 2021-04-14 maintenance release, update not required

- Docker image updated to Python 3.9.4 slim via PR [#41](https://github.com/rojopolis/spellcheck-github-actions/pull/41) from @dependabot

## 0.12.0 2021-02-22 maintenance release, update not required

- Docker image updated to Python 3.9.2 slim via PR [#38](https://github.com/rojopolis/spellcheck-github-actions/pull/38) from @dependabot

## 0.11.0 2021-02-19 feature release, update not required

- Added support for German spelling: `lang: de`, including: Swiss and Austrian dictionaries addressing issue [#35](https://github.com/rojopolis/spellcheck-github-actions/issues/35) via PR [#36](https://github.com/rojopolis/spellcheck-github-actions/pull/36). This is experimental and will need further investigation. Aspell support 53 different dictionaries and supporting them all increases the Docker image size significantly so dynamic loading of dictionaries has to be investigated further, without increasing build time to a point where a pre-built Docker image is not longer feasible

## 0.10.0 2021-02-06 feature release, update not required

- Added capability to specify a set of files in the action, bypassing the filename pattern specified in the configuration. Implementation from PR [#34](https://github.com/rojopolis/spellcheck-github-actions/pull/34) from Matt Calvert, @miff2000

## 0.9.1 2021-01-12 bug fix release, update not required

- Minor correction to the documentation, a significant change did not make it into 0.9.0, , PR [#32](https://github.com/rojopolis/spellcheck-github-actions/pull/32) from Pavel Skipenes, @pavelskipenes

## 0.9.0 2021-01-11 feature release, update not required

- Added new ability specify an alternative path to a configuration file, PR [#31](https://github.com/rojopolis/spellcheck-github-actions/pull/31) from Pavel Skipenes, @pavelskipenes

## 0.8.0 2021-01-08 feature release, update not required

- Added support for extensions for Python's Markdown, namely the `pymdown-extensions` introducing the `superfences` extension, which can be used to address certain issue, which cannot be handled by handling of codefences by the Python Markdown implementation out of the box

## 0.7.0 2020-12-14 maintenance release, update not required

- Docker image updated to Python 3.9.1 slim via PR [#27](https://github.com/rojopolis/spellcheck-github-actions/pull/27) from @dependabot

## 0.6.0 2020-10-18 feature release, update recommended

- Docker image updated to Python 3.9.0 slim

- Python requirement `lxml` updated to version 4.6.0, with wheel supporting Python 3.9.0

- Requirement `pyspelling` updated to version 2.6.1 from 2.6.0

- Python requirement `backrefs` updated to version 4.5

- Python requirement `beautifulsoup4` updated to version 4.9.3

- Python requirement `bracex` updated to version 2.0.1

- Python requirement `html5lib` updated to version 1.1

- Python requirement `Markdown` updated to version 3.3.1

- Python requirement `wcmatch` updated to version 7.1

Contribution to documentation by Michael Flaxman, @mflaxman

## 0.5.0 2020-06-05 feature release, update recommended

- The action now uses a DockerHub served image, which mean that the Docker image does not have to be built at every invocation

- The documentation has been updated and the use of the `wordlist.txt` is no longer default. You have to introduce it yourself into your configuration, meaning that everything still works as expected for existing configurations

- A minor bug introduced in 0.4.0 in the handling of the `wordlist.txt` was addressed

## 0.4.0 2020-05-28 feature release, update recommended

- Introduced support for: `yml` extension in addition to `yaml` for YAML configuration files. Please refer to the documentation for details

- Introduced support for hidden configuration files, so prefixing the spellcheck configuration file to make it less intrusive in your repository is now supported
  patch from @sbates130272, PR: [#7](https://github.com/rojopolis/spellcheck-github-actions/pull/7). Please refer to the documentation for details

- The default configuration has been limited to Markdown, please see additional examples in the `examples/` directory

- Updates to documentation, still work in progress

- Improved support to local development using Docker

- Release 0.3.0 (below) never made it to [the GitHub Marketplace](https://github.community/t/who-can-publish-an-action-to-the-marketplace/115602/3), this might be due to a missing `action.yml`

## 0.3.0 2020-02-14 bug fix release, update recommended

- Addressing issue with `wordlist.txt` file handling

- This release never made it to the GitHub Marketplace, this might be due to changes in GitHub requirements, please see following release 0.4.0

## 0.2.0 2019-05-24 feature release, update recommended

- Introducing support for custom configurations and dictionaries

## 0.1.0 2019-05-23 feature release

- Initial release by @rojopolis
