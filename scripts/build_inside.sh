#!/bin/sh
set -eu
sh /out/scripts/install-go-toolchain.sh /out/scripts/go-toolchain-selected.json
cp -a /upstream /src
cd /src
git apply /out/scripts/patches/0000-security-baseline.patch
printf '%s\n' '77bd727a99e753db3a11b3745675cadff93c691bd6267cddd142b3b184a0a80e  go.mod' '4cc9e5359b86d20778a3e14a0733808362975a04d14e48c212813fe09430a34f  go.sum' | sha256sum -c -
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
export SOURCE_DATE_EPOCH=1797561391
for target in linux-amd64 linux-arm64; do
 arch=${target#linux-}
 mkdir -p /out/bin/$target
 CGO_ENABLED=0 GOOS=linux GOARCH=$arch go build -p 1 -trimpath -buildvcs=false -ldflags "-s -w -buildid= -X github.com/googleapis/mcp-toolbox/cmd.buildType=flowsteward.mongodb -X github.com/googleapis/mcp-toolbox/cmd.commitSha=546b0a379687e9128fd5016205992b290969e7cf" -o /out/bin/$target/toolbox .
 chmod 0755 /out/bin/$target/toolbox
 echo "[PASS] $target $(stat -c %s /out/bin/$target/toolbox) bytes"
done
sha256sum -c /tmp/fs-module-lock
