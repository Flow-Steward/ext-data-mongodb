#!/bin/sh
set -eu
sh /out/scripts/install-go-toolchain.sh /out/scripts/go-toolchain-selected.json
cp -a /upstream /src
cd /src
git apply /out/scripts/patches/0000-security-baseline.patch
printf '%s\n' 'e4c86f2683c518d6fa79825258234c8d52fb4a6438e57ba99494aa44ea828071  go.mod' 'a492c07d854ed0dfbb15f4ac49398e5d5ec6e8be0932b61c94bc8df39878aad8  go.sum' | sha256sum -c -
export GOFLAGS=-mod=readonly GOTOOLCHAIN=local GOMAXPROCS=2
test "$(go version | cut -d ' ' -f 3)" = go1.27.5
git apply /out/scripts/patches/0000-approved-prebuilt-profiles.patch
git apply /out/scripts/patches/0001-flowsteward-mongodb-safety.patch
cat > cmd/internal/imports.go <<'IMPORTS'
package internal
import (
	_ "github.com/googleapis/mcp-toolbox/internal/sources/mongodb"
	_ "github.com/googleapis/mcp-toolbox/internal/tools/mongodb/mongodbaggregate"
	_ "github.com/googleapis/mcp-toolbox/internal/tools/mongodb/mongodbfind"
	_ "github.com/googleapis/mcp-toolbox/internal/tools/mongodb/mongodbfindone"
	_ "github.com/googleapis/mcp-toolbox/internal/tools/mongodb/mongodbinsertone"
	_ "github.com/googleapis/mcp-toolbox/internal/tools/mongodb/mongodbinsertmany"
	_ "github.com/googleapis/mcp-toolbox/internal/tools/mongodb/mongodbupdateone"
	_ "github.com/googleapis/mcp-toolbox/internal/tools/mongodb/mongodbupdatemany"
	_ "github.com/googleapis/mcp-toolbox/internal/tools/mongodb/mongodbdeleteone"
	_ "github.com/googleapis/mcp-toolbox/internal/tools/mongodb/mongodbdeletemany"
)
IMPORTS
# Literal registrations: no prompts/resources or unapproved database tools.
test "$(grep -c 'internal/' cmd/internal/imports.go)" = 10
sha256sum go.mod go.sum > /tmp/fs-module-lock
go test -p 1 ./internal/sources/mongodb ./internal/tools/mongodb/... -count=1
export SOURCE_DATE_EPOCH=1796965535
for target in linux-amd64 linux-arm64; do
 arch=${target#linux-}
 mkdir -p /out/bin/$target
 CGO_ENABLED=0 GOOS=linux GOARCH=$arch go build -p 1 -trimpath -buildvcs=false -ldflags "-s -w -buildid= -X github.com/googleapis/mcp-toolbox/cmd.buildType=flowsteward.mongodb -X github.com/googleapis/mcp-toolbox/cmd.commitSha=a06773c5df4df550eec0bc52e43f3d336a70c5b5" -o /out/bin/$target/toolbox .
 chmod 0755 /out/bin/$target/toolbox
 echo "[PASS] $target $(stat -c %s /out/bin/$target/toolbox) bytes"
done
sha256sum -c /tmp/fs-module-lock
