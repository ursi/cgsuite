#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: ./run.sh [--clean] [--rebuild]

Builds and runs CGSuite desktop app on Linux/Nix.

Options:
  --clean     Remove in-repo build/cache state before building
  --rebuild   Force Maven rebuild even if artifacts exist
  -h, --help  Show this help text
EOF
}

CLEAN=0
REBUILD=0
for arg in "$@"; do
  case "$arg" in
    --clean) CLEAN=1 ;;
    --rebuild) REBUILD=1 ;;
    -h|--help) usage; exit 0 ;;
    *)
      echo "Unknown argument: $arg" >&2
      usage
      exit 1
      ;;
  esac
done

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DESKTOP_DIR="$ROOT_DIR/desktop-app"
CORE_DIR="$ROOT_DIR/lib/core"
JFX_DIR="$ROOT_DIR/lib/jfx-bundle"
JAVA_FX_BUILD_IMPL="$DESKTOP_DIR/JavaFX/nbproject/build-impl.xml"

require_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Missing required command: $1" >&2
    exit 1
  fi
}

require_cmd java
require_cmd mvn
require_cmd ant

ensure_javafx_build_impl() {
  if [[ -f "$JAVA_FX_BUILD_IMPL" ]]; then
    return
  fi

  echo "JavaFX NetBeans build harness file missing; recreating it..."
  mkdir -p "$(dirname "$JAVA_FX_BUILD_IMPL")"
  cat > "$JAVA_FX_BUILD_IMPL" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!--
*** GENERATED FROM project.xml - DO NOT EDIT  ***
***         EDIT ../build.xml INSTEAD         ***
-->
<project name="org.cgsuite.libs.javafx-impl" basedir="..">
    <fail message="Please build using Ant 1.7.1 or higher.">
        <condition>
            <not>
                <antversion atleast="1.7.1"/>
            </not>
        </condition>
    </fail>
    <property file="nbproject/private/suite-private.properties"/>
    <property file="nbproject/suite.properties"/>
    <fail unless="suite.dir">You must set 'suite.dir' to point to your containing module suite</fail>
    <property file="${suite.dir}/nbproject/private/platform-private.properties"/>
    <property file="${suite.dir}/nbproject/platform.properties"/>
    <macrodef name="property" uri="http://www.netbeans.org/ns/nb-module-project/2">
        <attribute name="name"/>
        <attribute name="value"/>
        <sequential>
            <property name="@{name}" value="${@{value}}"/>
        </sequential>
    </macrodef>
    <macrodef name="evalprops" uri="http://www.netbeans.org/ns/nb-module-project/2">
        <attribute name="property"/>
        <attribute name="value"/>
        <sequential>
            <property name="@{property}" value="@{value}"/>
        </sequential>
    </macrodef>
    <property file="${user.properties.file}"/>
    <nbmproject2:property name="harness.dir" value="nbplatform.${nbplatform.active}.harness.dir" xmlns:nbmproject2="http://www.netbeans.org/ns/nb-module-project/2"/>
    <nbmproject2:property name="nbplatform.active.dir" value="nbplatform.${nbplatform.active}.netbeans.dest.dir" xmlns:nbmproject2="http://www.netbeans.org/ns/nb-module-project/2"/>
    <nbmproject2:evalprops property="cluster.path.evaluated" value="${cluster.path}" xmlns:nbmproject2="http://www.netbeans.org/ns/nb-module-project/2"/>
    <fail message="Path to 'platform' cluster missing in $${cluster.path} property or using corrupt Netbeans Platform (missing harness).">
        <condition>
            <not>
                <contains string="${cluster.path.evaluated}" substring="platform"/>
            </not>
        </condition>
    </fail>
    <import file="${harness.dir}/build.xml"/>
</project>
EOF
}

if [[ -n "${NETBEANS_ROOT:-}" ]]; then
  NB_ROOT="$NETBEANS_ROOT"
else
  require_cmd netbeans
  NB_BIN="$(command -v netbeans)"
  NB_ROOT="$(cd "$(dirname "$NB_BIN")/../netbeans" && pwd -P)"
fi

NB_HARNESS="${NETBEANS_HARNESS:-$NB_ROOT/harness}"

if [[ ! -d "$NB_ROOT" ]]; then
  echo "NetBeans root not found: $NB_ROOT" >&2
  exit 1
fi

if [[ ! -d "$NB_HARNESS" ]]; then
  echo "NetBeans harness not found: $NB_HARNESS" >&2
  exit 1
fi

if [[ "$CLEAN" -eq 1 ]]; then
  echo "Cleaning in-repo build/cache state..."
  rm -rf "$DESKTOP_DIR/build" "$DESKTOP_DIR"/*/build
fi

JFX_VERSION="$(grep -m1 -oE '<jfx.version>[^<]+' "$JFX_DIR/pom.xml" | sed 's/<jfx.version>//')"
if [[ -z "$JFX_VERSION" ]]; then
  echo "Could not determine jfx.version from $JFX_DIR/pom.xml" >&2
  exit 1
fi

JFX_MAIN="$JFX_DIR/target/cgsuite-jfx-bundle-${JFX_VERSION}-jar-with-dependencies.jar"
JFX_ALIAS="$JFX_DIR/target/cgsuite-jfx-bundle-mac-${JFX_VERSION}-jar-with-dependencies.jar"

shopt -s nullglob
CORE_ARTIFACTS=("$CORE_DIR"/target/cgsuite-core-*-jar-with-dependencies.jar)
shopt -u nullglob

if [[ "$REBUILD" -eq 1 ]] || [[ ${#CORE_ARTIFACTS[@]} -eq 0 ]]; then
  echo "Building core library..."
  mvn -DskipTests package -f "$CORE_DIR/pom.xml"
else
  echo "Core library already built, skipping Maven build."
fi

if [[ "$REBUILD" -eq 1 ]] || [[ ! -f "$JFX_MAIN" ]]; then
  echo "Building JavaFX bundle (linux classifier)..."
  mvn -DskipTests -Djfx.classifier=linux package -f "$JFX_DIR/pom.xml"
else
  echo "JavaFX bundle already built, skipping Maven build."
fi

if [[ ! -f "$JFX_MAIN" ]]; then
  echo "Expected JavaFX bundle not found after build: $JFX_MAIN" >&2
  exit 1
fi

echo "Ensuring expected JavaFX alias exists..."
cp -f "$JFX_MAIN" "$JFX_ALIAS"

ensure_javafx_build_impl

echo "Launching CGSuite desktop app..."
exec ant \
  -f "$DESKTOP_DIR/build.xml" \
  -Dnbplatform.default.netbeans.dest.dir="$NB_ROOT" \
  -Dnbplatform.default.harness.dir="$NB_HARNESS" \
  run
