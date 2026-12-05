# ai-sdk — rules for agents changing these libraries

Read `README.md` first. Each top-level directory is one Go module and one GitHub
repository (`github.com/testapiw/ai-sdk-<dir>`); consumers are other agents.

1. Standard library only. A module never imports another module of ai-sdk; connect
   them with small interfaces or function types defined by the consumer side.
   Exception: a driver module (`queue-nats`) imports the abstraction it implements and
   the external client it wraps; such dependencies live only in driver modules.
2. Speed and memory first: no allocations or locks on hot paths without a benchmark
   showing they are needed; every hot path has a benchmark (`make bench`).
3. Telemetry never blocks the caller: bounded queues, drop and count.
4. Every exported symbol has a doc comment with its contract (concurrency, ownership of
   buffers, cost, defaults). No other comments unless the code would mislead without one.
5. Every change ships with tests; `make check` (gofmt, vet, `-race` tests) must pass.
6. Public API changes: update the module's `README.md` and `skills/<name>/SKILL.md`
   in the same change. Breaking changes need a new major version (`/v2`).
7. Nothing project-specific: no product, site or company names in code.
8. Never log or return secrets or personal data; mask credentials in errors.
