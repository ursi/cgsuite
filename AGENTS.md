# CGSuite desktop app runbook (Linux/Nix)

This is the current, reproducible process to run the desktop app from a clean checkout.

## Prerequisites

- Java 17
- Maven
- Ant
- NetBeans

Nix option (recommended in this repo):

```bash
nix develop
```

The dev shell from `flake.nix` provides `ant`, `jdk`, `maven`, `netbeans`, and `scala`.

## One-command run (preferred)

From repo root:

```bash
./run.sh
```

Useful flags:

- `./run.sh --clean` clears in-repo build/runtime state first (`desktop-app/build` and `desktop-app/*/build`)
- `./run.sh --rebuild` forces Maven rebuild even if artifacts exist

`run.sh` behavior:

- Detects NetBeans root/harness from `which netbeans` (or uses `NETBEANS_ROOT` / `NETBEANS_HARNESS` if set)
- Builds `lib/core` only if needed
- Builds `lib/jfx-bundle` with `-Djfx.classifier=linux` only if needed
- Creates/refreshes `lib/jfx-bundle/target/cgsuite-jfx-bundle-mac-<version>-jar-with-dependencies.jar` alias
- Recreates missing `desktop-app/JavaFX/nbproject/build-impl.xml` automatically (important after `git clean -xd`)
- Launches desktop app with Ant and explicit NetBeans platform/harness paths

## Manual run (if not using `run.sh`)

From repo root:

```bash
cd lib/core
mvn -DskipTests package

cd ../jfx-bundle
mvn -DskipTests -Djfx.classifier=linux package

cp target/cgsuite-jfx-bundle-17.0.6-jar-with-dependencies.jar \
   target/cgsuite-jfx-bundle-mac-17.0.6-jar-with-dependencies.jar

cd ../../desktop-app
ant \
  -Dnbplatform.default.netbeans.dest.dir=/nix/store/<hash>-netbeans-29/netbeans \
  -Dnbplatform.default.harness.dir=/nix/store/<hash>-netbeans-29/netbeans/harness \
  run
```

Notes:

- `-Djfx.classifier=linux` is required for JavaFX dependency resolution.
- The `...-mac-...` alias jar is still required by current desktop-app release wiring.
- If `desktop-app/JavaFX/nbproject/build-impl.xml` is missing, direct `ant run` fails; `run.sh` recreates it automatically.

## Startup warning cleanup applied

`desktop-app/nbproject/platform.properties` now disables these modules:

- `org.netbeans.api.xml.ui`
- `org.netbeans.modules.languages.env`
- `org.netbeans.modules.languages.go`
- `org.netbeans.modules.languages.hcl`
- `org.netbeans.modules.languages.jflex`
- `org.netbeans.modules.svg`

This removes the "Warning - could not install some modules" block related to SVG/XML/CSL dependencies.

## Cache/state locations

During `ant run`, userdir is in-repo:

- `desktop-app/build/testuserdir`

Relevant subpaths:

- Module state: `desktop-app/build/testuserdir/config/Modules/`
- NetBeans caches: `desktop-app/build/testuserdir/var/cache/`

Clear in-repo runtime/build state:

```bash
rm -rf desktop-app/build desktop-app/*/build
```

Optional global NetBeans reset:

```bash
mv ~/.netbeans ~/.netbeans.bak
```

## Expected non-blocking warnings

- `package com.apple.eio not in java.desktop` (Mac-specific export on Linux)
- NetBeans dependency-upgrade/deprecation warnings for older module metadata
- GTK pixbuf warning depending on local GTK setup

These warnings were observed while the app still launched successfully.
