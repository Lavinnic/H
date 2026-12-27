# Database migration candidates

The SQL files here are source candidates only. They are intentionally outside `src/main/resources/db/migration` because the combined source contains duplicate Flyway versions and conflicting schema layouts. Before activation, produce one ordered migration chain, verify all referenced tables/functions, and run both clean-install and upgrade tests. See `MIGRATION_RECONCILIATION_REQUIRED.json`.
