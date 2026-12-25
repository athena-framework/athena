# Configuration

OUTPUT_DIR := './site'

# Binaries
# Scoped to the justfile so do not need to be exported

UV := 'uv'

# Needs to be exported so that the `spec` component can pick up on the customized $CRYSTAL env var.

export CRYSTAL := 'crystal'

_default:
    @just --list --unsorted

# Installs Crystal shard dependencies
[group('dev')]
install:
    SHARDS_OVERRIDE=shard.dev.yml shards update

# Run shard entrypoint with live reload
[group('dev')]
watch shard:
    watchexec --restart --watch=src/ --emit-events-to=none --clear --no-project-ignore -- {{ CRYSTAL }} run src/components/{{ shard }}/src/{{ if shard == 'framework' { 'athena' } else { 'athena-' + shard } }}.cr

# Run tests with live reload
[group('dev')]
watch-test shard:
    watchexec --restart --watch=src/ --emit-events-to=none --clear --no-project-ignore -- {{ CRYSTAL }} spec src/components/{{ shard }}/

# Run test suite
[group('dev')]
test shard='all':
    ./scripts/test.sh {{ shard }} all

# Run unit tests only
[group('dev')]
test-unit shard='all':
    ./scripts/test.sh {{ shard }} unit

# Run compiled tests only
[group('dev')]
test-compiled shard='all':
    ./scripts/test.sh {{ shard }} compiled

# Run all linters (format + ameba + spellcheck)
[group('check')]
lint: spellcheck format ameba

# Check Crystal formatting
[group('check')]
format:
    {{ CRYSTAL }} tool format --check

# Fix Crystal formatting issues
[group('check')]
format-fix:
    {{ CRYSTAL }} tool format

# Run Ameba static analysis
[group('check')]
ameba:
    ./lib/ameba/bin/ameba.cr

# Run typos spellchecker
[group('check')]
spellcheck:
    typos

# Build the docs
[group('docs')]
build-docs: _symlink_lib
    DISABLE_MKDOCS_2_WARNING=true NO_MKDOCS_2_WARNING=1 {{ UV }} run --frozen mkdocs build -d {{ OUTPUT_DIR }}

# Serve live-preview of the docs
[group('docs')]
serve-docs: _symlink_lib
    DISABLE_MKDOCS_2_WARNING=true NO_MKDOCS_2_WARNING=1 {{ UV }} run --frozen mkdocs serve --livereload

# Clean docs build artifacts
[group('docs')]
clean-docs:
    rm -rf {{ OUTPUT_DIR }}
    find src/ -type d -name "site" -exec rm -rf {} +

# Create a new change file
[group('administrative')]
change:
    changie new

# Batch change files into a version changelog
[group('administrative')]
batch project version='patch':
    changie batch --project {{ project }} {{ version }}

# Batch only the change files of the provided PRs into a patch version changelog
[group('administrative')]
batch-patch project +prs:
    #!/usr/bin/env bash
    set -euo pipefail

    # Kinds are capitalized, so this does not match projects that share a prefix, e.g. `http` and `http-kernel`.
    FILES=$(grep -lE 'PR: "({{ replace(prs, ' ', '|') }})"' .changes/unreleased/{{ project }}-[A-Z]*.yaml)

    # Changie batches every file in `unreleasedDir`, so point it at a directory with only the selected ones.
    mkdir .changes/selected
    mv $FILES .changes/selected/
    CHANGIE_CONFIG_PATH=<(sed 's/^unreleasedDir: .*/unreleasedDir: selected/' .changie.yaml) changie batch --project {{ project }} patch
    rmdir .changes/selected

# Merge pending changelogs into CHANGELOG.md
[group('administrative')]
merge:
    changie merge

# Upgrade Python dependencies
[group('administrative')]
upgrade:
    {{ UV }} lock --upgrade

# Clean build artifacts and docs
[group('administrative')]
clean: clean-docs
    rm -rf .venv

_symlink_lib:
    @ for shardDir in $(find -L src/ -maxdepth 3 -type f -name shard.yml | xargs -I{} dirname {} | sort); do \
      ln --force --verbose --symbolic {{ (invocation_directory_native() / 'lib') }} "$shardDir/lib"; \
    done
