#!/bin/sh
# Gives Xcode Cloud the team ID that the public repository leaves out.
set -eu
printf 'DEVELOPMENT_TEAM = %s\n' "${CI_TEAM_ID:?}" > "${CI_PRIMARY_REPOSITORY_PATH:?}/Config/Local.xcconfig"
