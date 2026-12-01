# Rails tests

Follow the project's existing runner, fixtures/factories, and helpers. Do not migrate test infrastructure to match this reference.

Test observable domain behavior and HTTP contracts. Use a failing reproduction for a regression when practical, then verify the fix. Add failure-path coverage when it protects a meaningful risk such as unauthorized access, invalid input, partial persistence, or duplicate delivery. Existing coverage may already establish the contract.

Controller/request tests should send the inputs real clients send, including empty form fields where relevant. Assert both response behavior and important state changes. For tenant boundaries, exercise a record owned by another tenant.

Run focused tests while iterating. Broaden verification when the changed interfaces or shared infrastructure warrant it, and reuse completed evidence until new changes invalidate it. Report the commands and actual results; an unrun suite is not a green suite.

## Isolated test databases

Several agents or shells often run the suite at once. With SQLite they share `storage/test.sqlite3` (and the
`_0`, `_1`… copies parallel workers make): one run's schema load purges another's data, and writers lock each other
out. Give every run its own files instead of asking runs to take turns:

- Read the test database path from an env var in `config/database.yml`, e.g.
  `database: <%= ENV.fetch("TEST_DATABASE", "storage/test.sqlite3") %>`, and key the test Active Storage root
  (`config/storage.yml`) by the same run id.
- Set both in one small file required at the top of `test/test_helper.rb`, before `config/environment` loads:
  skip when a run id is already set (an outer `bin/ci` owns it), use `<prefix>-<pid>`, and remove the run's
  `storage/test-<run>.sqlite3*` and storage dir in an `at_exit` guarded by `Process.pid == owner` (forked workers
  inherit the hook). Sweep files of dead pids at start, since a killed run never reaches `at_exit`.
- Have `bin/ci` start the same run before its steps so setup, tests and seeds share one database.
- Rails' `maintain_test_schema` loads the schema into each fresh file; no `db:test:prepare` step is needed.
- Postgres/MySQL: the same idea with a per-run database name, dropped on exit.

Check it by running two suites at once and confirming each uses its own file and leaves nothing behind.
