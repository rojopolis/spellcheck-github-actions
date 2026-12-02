---
name: release-prep
description: Prepare a new release - bump action.yml image version, verify CHANGELOG entry and stage changes
disable-model-invocation: true
---

Args: VERSION (e.g. 0.61.0)

`build.pl` requires exactly one of `--build-only` or `--skip-docker` — there is no flagless mode. Which one applies, and when, depends on whether this release changes the Docker image's content:

Steps:

1. Decide whether this release changes the Docker image's content (a change to the `Dockerfile`, to the apt/pip dependencies, or to any file the `Dockerfile` `COPY`s into the image: `entrypoint.sh`, `requirements.txt`, `constraint.txt`, `spellcheck.yaml`, `pwc.py`, `check_wordlists.py`, `summarize.py`) or is action-metadata-only (e.g. a version-number-only release like `1.0.1`).

2. Check `CHANGELOG.md` for an entry matching `$VERSION`. If none exists, warn and stop — ask the user to add a changelog entry before continuing. Do this **before** step 3: `--build-only` below already pushes the version-specific image tag to Docker Hub, so an abandoned release past this point leaves a visible (though not floating-tag-moving) image behind even though the release-prep PR was never merged.

3. If the image is changing, run this now, **before** touching `action.yml` — `action.yml` can only be digest-pinned once the new image has actually been built and pushed:
   ```bash
   perl scripts/build.pl --build-only $VERSION
   ```
   This builds and pushes the version-specific Docker image tag only (never the floating `vN` / `latest` tags), then prints the new image's digest and the exact `action.yml` image reference to use. If the image is unchanged, skip this step — `action.yml` keeps whatever digest-pinned reference it already has.

4. Update `action.yml`:
   - Image changing: set `image:` to the `docker://jonasbn/github-action-spellcheck:$VERSION@sha256:...` reference step 3 printed.
   - Image unchanged: leave `action.yml`'s `image:` value untouched (it may still reference an older version's digest — that's expected; see the `1.0.1` release for precedent).

5. Update `README.md` - change the referenced use in the various configuration examples to match the new version:
   `uses: rojopolis/spellcheck-github-actions@$VERSION`

6. Create a PR for the changes to `action.yml` (if changed), `README.md`, and the changelog entry in `CHANGELOG.md`. Wait for the PR to be merged before proceeding.

7. On merge, tag and publish the release:
   ```bash
   perl scripts/build.pl --skip-docker $VERSION
   ```
   This never builds or pushes a Docker image — it requires `action.yml`'s image to already be digest-pinned (true in both cases above), then promotes the floating Docker tags (`vN`, and `latest` where applicable) from that pinned digest, moves the floating git tag, pushes git tags, and creates the GitHub release.

8. Check the return value of the build script. If it fails, show the error and stop.

   As of `1.0.0`, the script fails loudly (non-zero exit, clear message) instead of silently continuing: every Docker/git/gh command's exit status is checked, and `--build-only` and `--skip-docker` both preflight-check that Docker Hub credentials are configured (and Buildx is available) before touching the registry, and verify each pushed or promoted tag is actually visible on Docker Hub afterward.

   The floating tag it moves is derived from `$VERSION`'s major (`v0` for `0.x.x`, `v1` for `1.x.x`, …) rather than hardcoded to `v0`, and each major's floating tag moves independently — so releasing a security backport to an older major after a newer major exists only moves that older major's tag. `latest` only moves if `$VERSION` is the highest version released across all majors, so a backport can never regress `latest`.

9. Confirm the tag was pushed
