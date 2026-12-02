#!/usr/bin/env perl

use warnings;
use strict;
use v5.10.0;
use autodie qw(:all);   # Recommended more: defaults and system/exec.
use version;

sub validate_version_format {
    my ($version) = @_;
    if ($version !~ m/^\d+\.\d+\.\d+$/) {
        die "Usage build.pl <version> (expected major.minor.patch, e.g. 1.0.0)\n";
    }
    return $version;
}

sub major_version {
    my ($version) = @_;
    my ($major) = $version =~ /^(\d+)\./;
    return $major;
}

sub floating_tag_name {
    my ($version) = @_;
    return 'v' . major_version($version);
}

sub existing_release_tags {
    my (@tags) = @_;
    return grep { /^\d+\.\d+\.\d+$/ } @tags;
}

sub is_new_latest {
    my ($candidate, @existing_tags) = @_;
    my $candidate_v = version->parse($candidate);
    my $max_v = $candidate_v;
    foreach my $tag (@existing_tags) {
        my $v = version->parse($tag);
        $max_v = $v if $v > $max_v;
    }
    return $candidate_v == $max_v;
}

sub run_or_die {
    my ($cmd) = @_;
    say $cmd;
    # autodie's :all wraps the system() builtin and throws its own verbose,
    # stack-traced exception on a nonzero exit; CORE::system bypasses that
    # override so this sub's own exit/signal handling below actually runs
    # and produces the clear, single-line message callers test against.
    CORE::system($cmd);
    if ($? == -1) {
        die "Failed to execute '$cmd': $!\n";
    }
    elsif ($? & 127) {
        die sprintf("Command '%s' died with signal %d\n", $cmd, $? & 127);
    }
    elsif ($? >> 8 != 0) {
        die sprintf("Command '%s' failed with exit code %d\n", $cmd, $? >> 8);
    }
    return 1;
}

sub capture_or_die {
    my ($cmd) = @_;
    my $out = qx{$cmd};
    if ($? == -1) {
        die "Failed to execute '$cmd': $!\n";
    }
    elsif ($? & 127) {
        die sprintf("Command '%s' died with signal %d\n", $cmd, $? & 127);
    }
    elsif ($? >> 8 != 0) {
        die sprintf("Command '%s' failed with exit code %d\n", $cmd, $? >> 8);
    }
    return $out;
}

sub current_commit {
    my $sha = capture_or_die('git rev-parse HEAD');
    chomp $sha;
    return $sha;
}

sub git_tag_exists_locally {
    my ($tag) = @_;
    my $out = capture_or_die("git tag --list $tag");
    return $out =~ /\S/ ? 1 : 0;
}

sub git_tag_exists_remotely {
    my ($tag, $remote) = @_;
    $remote //= 'origin';
    my $out = capture_or_die("git ls-remote --tags $remote $tag");
    return $out =~ /\S/ ? 1 : 0;
}

sub dockerhub_login_configured {
    my ($config_path) = @_;
    return 0 unless -f $config_path;
    open my $fh, '<', $config_path or return 0;
    my $json = do { local $/; <$fh> };
    close $fh;
    return $json =~ /credsStore|credHelpers/
        || $json =~ /(?:docker\.io|index\.docker\.io)/
        ? 1 : 0;
}

sub targets_for {
    my ($version, @all_tags) = @_;
    my @targets = ($version, floating_tag_name($version));
    push @targets, 'latest' if is_new_latest($version, existing_release_tags(@all_tags));
    return @targets;
}

sub floating_targets_for {
    my ($version, @all_tags) = @_;
    # The floating Docker tags (vN, and latest where applicable) are the
    # targets_for() list minus the version-specific tag itself.
    return grep { $_ ne $version } targets_for($version, @all_tags);
}

sub action_yml_image_reference {
    my ($content) = @_;
    # Anchored to the active `image:` line itself (not just any matching
    # substring in the file), so a commented-out or example reference
    # elsewhere in action.yml can't be mistaken for the real one.
    my (undef, $image) = $content =~ m{^\s*image:\s*(['"])(docker://jonasbn/github-action-spellcheck:[^'"]+)\1\s*$}m;
    return $image;
}

sub action_yml_image_version {
    my ($content) = @_;
    my $image = action_yml_image_reference($content);
    return unless defined $image;
    my ($version) = $image =~ m{^docker://jonasbn/github-action-spellcheck:(\d+\.\d+\.\d+)(?:\@sha256:[0-9a-f]{64})?$};
    return $version;
}

sub action_yml_image_pinned_by_digest {
    my ($content) = @_;
    my $image = action_yml_image_reference($content);
    return 0 unless defined $image;
    return $image =~ m{\@sha256:[0-9a-f]{64}$} ? 1 : 0;
}

sub parse_build_flags {
    my (@args) = @_;
    my ($build_only, $skip_docker) = (0, 0);
    my @rest;
    foreach my $arg (@args) {
        if ($arg eq '--build-only') {
            $build_only = 1;
        }
        elsif ($arg eq '--skip-docker') {
            $skip_docker = 1;
        }
        elsif ($arg =~ /^--/) {
            die "Unknown flag: $arg\n";
        }
        else {
            push @rest, $arg;
        }
    }
    return ($build_only, $skip_docker, @rest);
}

sub validate_build_mode {
    my ($build_only, $skip_docker) = @_;
    if ($build_only && $skip_docker) {
        die "Choose exactly one of --build-only or --skip-docker, not both\n";
    }
    if (!$build_only && !$skip_docker) {
        die "build.pl requires exactly one of --build-only or --skip-docker (the old no-flag mode has been retired - see issue #439)\n";
    }
    return 1;
}

sub validate_single_version_arg {
    my (@rest) = @_;
    if (not @rest) {
        die "Usage: build.pl --build-only|--skip-docker <version>\n";
    }
    if (@rest > 1) {
        my @extra = @rest[1 .. $#rest];
        die "Usage: build.pl --build-only|--skip-docker <version> (got extra argument(s): @extra)\n";
    }
    return $rest[0];
}

sub extract_digest_from_imagetools_output {
    my ($output) = @_;
    my ($digest) = $output =~ /^Digest:\s*(sha256:[0-9a-f]{64})\s*$/m;
    return $digest;
}

sub docker_image_digest {
    my ($image) = @_;
    my $out = capture_or_die("docker buildx imagetools inspect $image");
    my $digest = extract_digest_from_imagetools_output($out);
    if (not defined $digest) {
        die "Could not determine digest for $image\n";
    }
    return $digest;
}

sub docker_preflight {
    run_or_die('docker buildx version >/dev/null');

    my $docker_config = $ENV{DOCKER_CONFIG} ? "$ENV{DOCKER_CONFIG}/config.json" : "$ENV{HOME}/.docker/config.json";
    unless (dockerhub_login_configured($docker_config)) {
        die "No Docker Hub credentials found in $docker_config — run 'docker login' before releasing.\n";
    }

    return 1;
}

sub build_only_release {
    my ($version) = @_;

    if (not -f 'Dockerfile') {
        die "No Dockerfile found\n";
    }

    docker_preflight();

    # Only the version-specific tag is pushed here. Floating tags (vN, latest)
    # are promoted from the pinned digest by --skip-docker at final
    # publication, so an unreleased or backport build can never move them.
    my @targets = ($version);

    say 'Building Docker images for amd64 architecture';

    my $counter = 0;
    my $total = scalar @targets;

    foreach my $target (@targets) {
        say "Building $target ($counter/$total)";
        run_or_die "docker build --platform linux/amd64 --tag jonasbn/github-action-spellcheck:$target .";
        $counter++;
    }

    $counter = 0;

    say "Pushing Docker images to DockerHub";
    foreach my $target (@targets) {
        say "Pushing $target ($counter/$total)";
        run_or_die "docker push jonasbn/github-action-spellcheck:$target";
        $counter++;
    }

    # dockerhub_login_configured only confirms a credential helper or stored
    # token is present above - a stored token can still be expired. The
    # authoritative enforcement is the exit-code-checked docker push itself
    # (run_or_die) plus this post-push registry check, not the preflight.
    say 'Verifying pushed tags are visible on Docker Hub';
    foreach my $target (@targets) {
        run_or_die("docker buildx imagetools inspect jonasbn/github-action-spellcheck:$target >/dev/null");
    }

    my $digest = docker_image_digest("jonasbn/github-action-spellcheck:$version");
    say "Image digest for $version: $digest";
    say "action.yml image reference: docker://jonasbn/github-action-spellcheck:$version\@$digest";

    return;
}

sub tag_and_publish_release {
    my ($version) = @_;

    if (not -e '/opt/homebrew/bin/gh') {
        die "No gh found\n";
    }

    if (not -f 'action.yml') {
        die "No action.yml found\n";
    }

    open my $fh, '<', 'action.yml';
    my $action_yml = do { local $/; <$fh> };
    close $fh;

    my $image_version = action_yml_image_version($action_yml);

    # Reuses an already-published image, e.g. action.yml was pinned to an
    # older version's digest rather than a freshly built one - see issue
    # #439 for why building a new image per release isn't always possible
    # to do in that order.
    if (not defined $image_version) {
        die "Could not find a jonasbn/github-action-spellcheck image reference in action.yml\n";
    }
    if (not action_yml_image_pinned_by_digest($action_yml)) {
        die "--skip-docker requires action.yml's image to be pinned by digest (no new image is being built for $version)\n";
    }
    say "Skipping Docker build/push: action.yml already pins jonasbn/github-action-spellcheck:$image_version by digest";

    say "Releasing version: $version";

    run_or_die('git fetch --tags origin');

    # Promote the floating Docker tags (vN, and latest where this is the
    # highest release across all majors) from the digest-pinned image, so
    # they only ever point at an image that is actually being released.
    docker_preflight();
    my @all_tags = split /\n/, capture_or_die('git tag --list');
    my @floating_targets = floating_targets_for($version, @all_tags);
    (my $pinned_image = action_yml_image_reference($action_yml)) =~ s{^docker://}{};
    foreach my $target (@floating_targets) {
        run_or_die("docker buildx imagetools create --tag jonasbn/github-action-spellcheck:$target $pinned_image");
    }
    foreach my $target (@floating_targets) {
        run_or_die("docker buildx imagetools inspect jonasbn/github-action-spellcheck:$target >/dev/null");
    }

    # Updating the floating major-version tag (v0, v1, ...)
    my $floating_tag = floating_tag_name($version);

    if (git_tag_exists_locally($floating_tag)) {
        say "Deleting existing tag $floating_tag locally";
        run_or_die("git tag --delete $floating_tag");
    }

    if (git_tag_exists_remotely($floating_tag)) {
        say "Deleting existing tag $floating_tag remotely";
        run_or_die("git push --delete origin $floating_tag");
    }

    say "Tagging also as $floating_tag";
    run_or_die(qq{git tag --annotate $floating_tag --message "Tagging $floating_tag"});

    # Pushing tags
    say 'Pushing tags';
    say 'git push --tags';
    run_or_die 'git push --tags';

    # The tagging of the version number is a part of the release process, so not need
    # to create this tag separately. --target pins the release tag to the commit
    # actually checked out here, not the default branch's tip - required for a
    # backport release, where HEAD is an older major's commit, not master's.
    say 'Creating release on GitHub with auto generated release notes and discussion';
    my $release_target = current_commit();
    run_or_die "gh release create $version --target $release_target --discussion-category 'General' --generate-notes";

    return;
}

sub main {
    my (@args) = @_;

    my ($build_only, $skip_docker, @rest) = parse_build_flags(@args);
    validate_build_mode($build_only, $skip_docker);

    my $version = validate_single_version_arg(@rest);

    validate_version_format($version);

    if ($build_only) {
        build_only_release($version);
    }
    else {
        tag_and_publish_release($version);
    }

    exit 0;
}

main(@ARGV) unless caller;

1;
