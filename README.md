# ai-sdk — Go toolkits for AI agents

**ai-sdk is a set of Go libraries written for AI coding agents.** An agent (Claude Code
and similar) building a service picks the modules it needs, and each module brings a
**Claude skill** (`skills/<name>/SKILL.md`): rules, recipes and "do not" lists that teach
the agent to use the library correctly the first time. The READMEs give the process
diagram; doc comments state contracts (concurrency, buffer ownership, cost, defaults).

This repository is the index: the libraries live in their own repositories below.
Each is a separate Go module — import only what you need. Standard library only,
no dependencies between modules (they connect through small interfaces), fast hot paths
with benchmarks.

| Repository | Skill | What it does |
|---|---|---|
| [ai-sdk-http](https://github.com/testapiw/ai-sdk-http) | `httpx`, `httpc` | `httpx`: server pipeline (request id, timeout, security headers, body limit, access log + metrics, recover), handlers that return errors, RFC 9457 problem+json, static files with precompression, health checks, graceful shutdown. `httpc`: client for external APIs — retries, Retry-After, idempotency keys, circuit breaker, secret masking |
| [ai-sdk-logx](https://github.com/testapiw/ai-sdk-logx) | `logx` | `slog` JSON handler with 0 allocations; async UDP/unixgram shipping that never blocks; synchronous file for errors; request id from context; Loki via Vector |
| [ai-sdk-metrics](https://github.com/testapiw/ai-sdk-metrics) | `metrics` | lock-free counters, gauges, histograms with labels; Prometheus/VictoriaMetrics pull, Influx push over UDP; standard HTTP/outbound/queue/job observers; **ready Grafana dashboard** |
| [ai-sdk-notify](https://github.com/testapiw/ai-sdk-notify) | `notify` | alerts and mail: SMTP, Telegram, webhooks; routing by severity, dedup, retries, async queue; alerts straight from error logs |
| [ai-sdk-queue](https://github.com/testapiw/ai-sdk-queue) | `queue` | universal queue for any flow of data — orders, statuses, notifications, mailings, comments, payment webhooks: hand work over and carry on, nobody waits; workers, retries with backoff, dead letters, idempotency, typed JSON; in-memory driver |
| [ai-sdk-queue-nats](https://github.com/testapiw/ai-sdk-queue-nats) | `queue` | NATS JetStream driver for ai-sdk-queue: durable publish with dedup, durable pull consumers, redelivery delays |
| [ai-sdk-scheduler](https://github.com/testapiw/ai-sdk-scheduler) | `scheduler` | cron and `@every` jobs: time zones and DST, jitter, no overlap, one instance per cluster (Locker), run-now, status |

## Give the skills to your agent

In a Go project that uses the modules (after `go get`), copy their skills into the
project so Claude Code loads them:

```
curl -fsSL https://raw.githubusercontent.com/testapiw/ai-sdk/main/install-skills.sh | sh
```

or by hand: `cp -r "$(go list -m -f '{{.Dir}}' github.com/testapiw/ai-sdk-logx)"/skills/* .claude/skills/`.
Add a line to the project's `CLAUDE.md` naming the skills, e.g.
"HTTP via httpx/httpc, logs via logx, metrics via metrics — see the skills".

## How the modules fit together

```mermaid
flowchart LR
    APP["service main()"] --> LX["logx<br/>*slog.Logger"]
    APP --> MT["metrics<br/>Registry"]
    APP --> HX["httpx<br/>Stack, HandlerFunc"]
    APP --> HC["httpc<br/>Client per provider"]
    APP --> NT["notify<br/>Dispatcher"]
    HX -- "Options.Observe (func)" --> MT
    HC -- "Observer (interface)" --> MT
    HX -- "RequestIDAttr → logx.Options.Context" --> LX
    LX -- "Route{Sink: d.LogSink()}" --> NT
    NT -- "Doer = httpc.StdClient()" --> HC
    APP --> QU["queue<br/>Publisher / Consumer"]
    QN["queue-nats<br/>JetStream"] -- implements --> QU
    APP --> SC["scheduler<br/>jobs"]
    SC -. "app: job may publish work" .-> QU
    QU -. "app: consumer sends" .-> NT
    HX -. "app: webhook → Publish" .-> QU
```

Arrows are wiring done by the application, not imports: no module imports another
(`httpc` imports `httpx` inside the same module for the request id).

## Principles

1. **Speed first.** Hot paths are allocation-free and lock-free where possible
   (benchmarks in every module); I/O happens off the request path.
2. **Never block the caller on telemetry.** Logs and alerts are queued and dropped when
   the queue is full — with counters to see it.
3. **Durability where it matters.** Errors can be written synchronously to a local file.
4. **Standard library only.** No transitive dependencies to audit or update. The one
   exception is a driver module for an external system (`queue-nats` → `nats.go`), kept
   separate so that the abstraction it implements stays dependency-free.
5. **SOLID.** One responsibility per module; dependency inversion through tiny
   interfaces (`logx.Sink`, `httpc.Observer`, `notify.Channel`, `notify.Doer`,
   `httpx.ObserveFunc`, `queue.Broker`, `scheduler.Locker`); extension by new
   sinks/channels/drivers without edits.
6. **Libraries do not know each other's purpose; applications compose them.** Each
   library solves one problem — `queue` takes any flow of work off the caller,
   `notify` delivers messages, `scheduler` runs static periodic jobs. A module of the
   application wires them: e.g. a scheduled mailing fires → its handler publishes one
   message per recipient to `queue` → a consumer sends each through `notify`.
   CQRS split: write paths hand work over and return; read/export paths (consumers,
   collectors, scrape, push) run apart.
7. **Written for AI agents.** Doc comments state contracts (concurrency, ownership,
   costs), READMEs give the process diagram, skills give rules and recipes.

## Logs and metrics transport: why

- **Logs: async datagrams + synchronous file.** One encode, one enqueue on the request
  path; a background goroutine batches lines into datagrams (unixgram on the same host,
  UDP to another host). A slow or dead collector costs dropped lines, never latency.
  ERROR/CRITICAL can also be appended to a local file before the call returns (optional
  fsync) — the records you need during an incident survive a lost network.
- **Metrics: aggregate in memory, export totals.** Per-event UDP (StatsD) costs a syscall
  per event; an atomic add costs nanoseconds. Totals are scraped (`/metrics`) or pushed
  every N seconds as Influx line protocol over UDP — the hot path does no I/O at all.

## Use in a project

```
go get github.com/testapiw/ai-sdk-logx@latest github.com/testapiw/ai-sdk-metrics@latest \
       github.com/testapiw/ai-sdk-http@latest github.com/testapiw/ai-sdk-notify@latest \
       github.com/testapiw/ai-sdk-queue@latest github.com/testapiw/ai-sdk-queue-nats@latest \
       github.com/testapiw/ai-sdk-scheduler@latest
```

Observability stack: logs → Vector → Loki; metrics → Prometheus or VictoriaMetrics →
Grafana with the dashboard from ai-sdk-metrics (`grafana/service-overview.json`).

## Develop

Clone this repository and the module repositories into it (`./clone.sh`); `go.work`
joins them locally. `make check` (gofmt, vet, race tests), `make bench`.
Release: tag the module repository `vX.Y.Z`; breaking changes need a new major version.
