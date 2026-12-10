# Benchmarks

Scripts for measuring performance work, kept so a change can be measured again later.
They run against the development database, through the Rails runner:

```bash
bin/rails runner --skip-executor benchmarks/sector_map.rb camp17 1
```

Arguments are positional and each script documents its own at the top. Most take a tenant
schema name (`camp17`) because data lives in per-campaign schemas.

## Checking a refactor changes nothing

`map_snapshots.rb` saves the output of every page that draws a hex map. Run it before and
after a change to the map code and compare:

```bash
bin/rails runner --skip-executor benchmarks/map_snapshots.rb camp17 1 tmp/map_snapshots/before
# ...change the code...
bin/rails runner --skip-executor benchmarks/map_snapshots.rb camp17 1 tmp/map_snapshots/after
diff -r tmp/map_snapshots/before tmp/map_snapshots/after
```

## Conventions

- One script per question, named for what it measures (`sector_map.rb`, not `bench1.rb`).
- Use `benchmark-ips` (`require 'benchmark/ips'`) for comparing small pieces of code, and
  wall-clock timings over several warm runs for whole requests; always discard the first run,
  which pays for code loading and first-use caches.
- Bypass caches that would hide the work being measured, and say so in the script.
- Measure inside a real request where it matters: route helpers and `current_campaign` cost
  several times more there than in a bare `view_context`, so micro-benchmarks understate them.
- Note the baseline and the result in the commit that changes the code, not in the script.

For a request in the browser, rack-mini-profiler shows a timing badge on every page in
development; add `?pp=help` to a URL for its options, or `?pp=flamegraph` for a stackprof
flame graph of the request.

To find where time goes inside a script, wrap the code in stackprof and read the report:

```ruby
StackProf.run(mode: :wall, out: 'tmp/stackprof.dump', raw: true) { code_to_profile }
```

```bash
bundle exec stackprof tmp/stackprof.dump --text --limit 30
```
