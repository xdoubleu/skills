#!/usr/bin/env bash
. eval-lib.sh
new_repo repo
mkdir -p internal/release
echo 'module example.com/demo' > go.mod
commit "Initial commit"
push_main
git switch -qc release-notes
cat > internal/release/github.go <<'GO'
package release

import "net/http"

// GitHubClient publishes releases.
type GitHubClient interface {
	CreateRelease(tag string, draft bool) error
}

type githubClient struct{ http *http.Client }

func (c *githubClient) CreateRelease(tag string, draft bool) error {
	_, err := c.http.Post("https://api.github.com/repos/o/r/releases", "application/json", nil)
	return err
}
GO
cat > internal/release/publish.go <<'GO'
package release

import "os"

func Publish(c GitHubClient, tag string) error {
	return c.CreateRelease(tag, os.Getenv("REQUIRE_REVIEW") == "true")
}
GO
cat > internal/release/notify.go <<'GO'
package release

import "os"

func Message(tag string) string {
	if os.Getenv("REQUIRE_REVIEW") == "true" {
		return tag + " waits for review"
	}
	return tag + " is live"
}
GO
commit "Publish releases"
