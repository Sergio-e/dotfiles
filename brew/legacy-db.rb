# legacy-db: the existing host's native databases. Not for a new Mac: new test
# stacks run PostgreSQL 15 with pgvector in Compose, matching CI.
#
# pgvector stays pinned at 0.8.1, the last build for PostgreSQL 17. Check
# `brew list --pinned` before any deliberate upgrade.
brew "postgresql@17"            # keg-only; bash_profile adds its bin when present
brew "pgvector"
brew "redis"
