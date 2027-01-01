# bquilt 0.2.0: editing and checking patch stacks

On ARM64, serial push took about 1% less time than in 0.1.5 in the
repeat runs. The larger difference came from choosing how to push:
[selective refresh](#cost-of-selective-refresh) took 1.27–1.79 times
as long as transactional push with progress enabled.
Use `check` to test applicability and `--refresh-only` when you need
to rewrite specific patches. We measured serial quilt pushes here.
See the [parallel quilt comparison](benchmarks-0.1.4.md#reversible-quilt-stacks)
and the [kernel benchmarks](benchmarks-0.2.0.md) for other workloads.

## Ordinary commands

We compared the ARM64 Linux executables from CI runs
[52848315586](https://github.com/plusky/bquilt/actions/runs/52848315586)
and [53124151796](https://github.com/plusky/bquilt/actions/runs/53124151796)
on the 128-vCPU ThunderX2 guest (Linux 6.12.0-160100.10-default,
Btrfs, CPUs 0–7). We left caches and host settings alone.

| Executable | SHA-256 |
|---|---|
| bquilt 0.1.5 | `4e7e65426f0af06b11d210821b9c782630092684f84cc4fe4560af16b7190882` |
| bquilt 0.2.0 | `6df4b48785bfcd481b05964a0cc521ec8b94f80e7d536f1d6f062de383bd0481` |
| rapidquilt 0.7.1 | `455159ca943ab422d1ec97160c2602c7933e394863fdb833dcc2d3d71712b3a7` |

We reused the [reversible stacks](benchmarks-0.1.4.md#reversible-quilt-stacks).
Each hunk replaces one line with three context lines on each side.

- **Independent:** 512 patches each change a different 512-line file.
- **Chains:** 512 patches cycle through eight 512-line files.
- **Many hunks:** 192 patches each change a different 3,584-line file
  with 112 disjoint hunks.

We created and read a fresh tree before each command, with `LC_ALL=C`,
`QUILTRC=-`, a private home and temporary directory, and umask `022`.
Elapsed time covers startup through exit with both output streams captured.
Tree setup, verification and removal were outside the timer. We checked
status, stdout, stderr, paths, modes, file contents, series, applied list
and backups where applicable. Read-only checks also had to preserve
inode numbers, timestamps and link counts. Across both sections we
verified 726 invocations: 72 untimed checks, 468 elapsed samples,
180 separate GNU time runs and six separate traces.

Tables give medians. CPU is user plus system time per run; GNU time
reports each component in 10 ms increments. Changes use unrounded
elapsed medians; positive means slower. Short samples can vary with
host load.

### Strict checks and serial push

Median strict check time changed by −2.66% to +0.69%. The serial
repeat took 1.09–1.21% less time on 0.2.0, which finished sooner
in nine of twelve pairs on each series. File and descriptor call
totals were unchanged.

We ran `bquilt check --strict` and `bquilt --quilt push -a -q` for
ten alternating pairs each, plus two resource pairs. A separate serial
repeat used twelve alternating pairs and six resource pairs.

| Series | Command | Build | Elapsed (ms) | CPU (ms) | Minor / major faults | Peak KiB | Change vs 0.1.5 |
|---|---|---|---:|---:|---:|---:|---:|
| Independent | Strict | 0.1.5 | 89.88 | 80.0 | 4,675.0 / 0.0 | 20,040.0 | — |
| Independent | Strict | 0.2.0 | 87.49 | 80.0 | 4,675.5 / 0.0 | 19,490.0 | -2.66% |
| Independent | Serial | 0.1.5 | 490.34 | 465.0 | 147.0 / 0.0 | 3,152.0 | — |
| Independent | Serial | 0.2.0 | 488.57 | 450.0 | 145.0 / 0.0 | 2,594.0 | -0.36% |
| Independent | Serial repeat | 0.1.5 | 506.22 | 465.0 | 147.0 / 0.0 | 3,160.0 | — |
| Independent | Serial repeat | 0.2.0 | 500.21 | 465.0 | 146.0 / 0.0 | 2,594.0 | -1.19% |
| Chains | Strict | 0.1.5 | 40.89 | 35.0 | 248.0 / 0.0 | 3,142.0 | — |
| Chains | Strict | 0.2.0 | 41.17 | 25.0 | 247.5 / 0.0 | 2,056.0 | +0.69% |
| Chains | Serial | 0.1.5 | 489.85 | 445.0 | 148.0 / 0.0 | 3,152.0 | — |
| Chains | Serial | 0.2.0 | 482.61 | 435.0 | 145.0 / 0.0 | 2,568.0 | -1.48% |
| Chains | Serial repeat | 0.1.5 | 487.22 | 450.0 | 147.5 / 0.0 | 3,156.0 | — |
| Chains | Serial repeat | 0.2.0 | 481.32 | 445.0 | 146.0 / 0.0 | 3,078.0 | -1.21% |
| Many hunks | Strict | 0.1.5 | 186.49 | 175.0 | 12,021.0 / 0.0 | 50,250.0 | — |
| Many hunks | Strict | 0.2.0 | 183.95 | 170.0 | 12,017.5 / 0.0 | 49,160.0 | -1.36% |
| Many hunks | Serial | 0.1.5 | 343.18 | 315.0 | 327.0 / 0.0 | 3,160.0 | — |
| Many hunks | Serial | 0.2.0 | 341.44 | 310.0 | 316.0 / 0.0 | 3,072.0 | -0.51% |
| Many hunks | Serial repeat | 0.1.5 | 350.36 | 330.0 | 327.5 / 0.0 | 3,160.0 | — |
| Many hunks | Serial repeat | 0.2.0 | 346.53 | 320.0 | 316.0 / 0.0 | 3,080.0 | -1.09% |

Separate `strace -f -qq -c -e trace=%file,%desc` serial pushes counted the following calls:

| Series | 0.1.5 | 0.2.0 |
|---|---:|---:|
| Independent | 40,677 | 40,677 |
| Chains | 40,785 | 40,785 |
| Many hunks | 16,457 | 16,457 |

### Rapid push on the same inputs

Relative to 0.1.5, 0.2.0 took 6.37% longer on independent files
and 2.95% less time on chains. In the many-hunk repeat, the two
versions split the 18 rounds evenly. Compared with rapidquilt,
0.2.0 took 4.93% longer there while using less than half the peak
memory (64,542 vs 133,558 KiB) and incurring 3.68 times as many
minor faults.

For each run we moved `patches/series` to `series` in a **disposable
copy** and left the patches in `patches/`. We discarded the copy after
verification. The following commands disable backups, so you cannot
undo the push with `pop`:

```sh
bquilt --rapid push -a -q --threads 8 -F0 --backup=never
# On a separate fresh copy:
rapidquilt push -a -q --threads 8 -F0 --backup=never
```

We used all
six program orders once and two resource rounds. The many-hunk repeat
used all six orders three times and six separate resource rounds.

| Series | Command | Build | Elapsed (ms) | CPU (ms) | Minor / major faults | Peak KiB | Change vs 0.1.5 |
|---|---|---|---:|---:|---:|---:|---:|
| Independent | Rapid | 0.1.5 | 106.70 | 305.0 | 5,071.0 / 0.0 | 19,528.0 | — |
| Independent | Rapid | 0.2.0 | 113.50 | 310.0 | 5,076.5 / 0.0 | 17,928.0 | +6.37% |
| Independent | Rapid | rapidquilt | 163.15 | 340.0 | 2,376.0 / 0.0 | 62,206.0 | — |
| Chains | Rapid | 0.1.5 | 13.22 | 20.0 | 624.0 / 0.0 | 2,620.0 | — |
| Chains | Rapid | 0.2.0 | 12.83 | 20.0 | 619.0 / 0.0 | 2,052.0 | -2.95% |
| Chains | Rapid | rapidquilt | 15.68 | 35.0 | 193.0 / 0.0 | 42,270.0 | — |
| Many hunks | Rapid | 0.1.5 | 143.65 | 370.0 | 17,050.5 / 0.0 | 64,568.0 | — |
| Many hunks | Rapid | 0.2.0 | 145.57 | 365.0 | 16,912.0 / 0.0 | 64,032.0 | +1.33% |
| Many hunks | Rapid | rapidquilt | 131.50 | 360.0 | 5,322.0 / 0.0 | 129,622.0 | — |
| Many hunks | Rapid repeat | 0.1.5 | 135.70 | 370.0 | 17,023.0 / 0.0 | 64,054.0 | — |
| Many hunks | Rapid repeat | 0.2.0 | 138.40 | 380.0 | 17,012.5 / 0.0 | 64,542.0 | +2.00% |
| Many hunks | Rapid repeat | rapidquilt | 131.91 | 340.0 | 4,620.0 / 0.0 | 133,558.0 | — |

| Series | Median time vs rapidquilt | Faster than rapidquilt | Faster than 0.1.5 |
|---|---:|---:|---:|
| Independent | −30.43% | 5/6 | 2/6 |
| Chains | −18.16% | 5/6 | 4/6 |
| Many hunks (repeat) | +4.93% | 6/18 | 9/18 |

## Cost of selective refresh

The largest cost appeared on Many hunks. With progress enabled,
0.2.0 took 2,172.87 ms for selected refresh and 1,215.73 ms for
transactional push. Median peak RSS rose from 3,616 to 97,288 KiB.
Selected refresh time with progress changed by less than 1.3%
between releases on all three stacks.

Each run started with a fresh quilt stack using `patches/series`.
`--refresh-only` [selects quilt mode](cli.md#workflow-selection)
even without an explicit `--quilt`. We used four elapsed pairs and two separate resource pairs per
command, reversing command and build order on alternate rounds.
The first comparison used:

- JSON: `bquilt check --json`
- Debian: `bquilt check --json --profile=dpkg-source`
- Plan: `bquilt check --json --refresh-plan`
- Transactional, quiet: `bquilt --quilt push -a -q --transactional`
- Selected: `bquilt push -a --refresh-only PATCH`

We selected `p0256.patch` for Independent and Chains and `p0096.patch`
for Many hunks. All patches applied exactly. No patch needed rewriting,
so these measurements exclude publishing changed patch sources.

| Series | Command | Build | Elapsed (ms) | CPU (ms) | Minor / major faults | Peak KiB | Change vs 0.1.5 |
|---|---|---|---:|---:|---:|---:|---:|
| Independent | JSON | 0.1.5 | 96.22 | 85.0 | 4,703.5 / 0.0 | 21,592.0 | — |
| Independent | JSON | 0.2.0 | 91.34 | 80.0 | 4,702.0 / 0.0 | 20,488.0 | -5.07% |
| Independent | Debian | 0.1.5 | 91.34 | 80.0 | 4,703.5 / 0.0 | 21,592.0 | — |
| Independent | Debian | 0.2.0 | 91.98 | 75.0 | 4,700.0 / 0.0 | 20,484.0 | +0.71% |
| Independent | Plan | 0.1.5 | 230.71 | 230.0 | 9,190.0 / 0.0 | 39,000.0 | — |
| Independent | Plan | 0.2.0 | 229.73 | 225.0 | 9,187.0 / 0.0 | 37,896.0 | -0.43% |
| Independent | Transactional, quiet | 0.1.5 | 1,306.56 | 1,005.0 | 274.5 / 0.0 | 3,160.0 | — |
| Independent | Transactional, quiet | 0.2.0 | 1,284.72 | 990.0 | 271.5 / 0.0 | 2,056.0 | -1.67% |
| Independent | Selected | 0.1.5 | 1,798.18 | 1,495.0 | 9,355.0 / 0.0 | 40,016.0 | — |
| Independent | Selected | 0.2.0 | 1,791.91 | 1,465.0 | 9,353.0 / 0.0 | 38,944.0 | -0.35% |
| Chains | JSON | 0.1.5 | 44.71 | 35.0 | 276.5 / 0.0 | 3,160.0 | — |
| Chains | JSON | 0.2.0 | 45.29 | 30.0 | 274.5 / 0.0 | 2,056.0 | +1.29% |
| Chains | Debian | 0.1.5 | 44.66 | 30.0 | 270.0 / 0.0 | 3,148.0 | — |
| Chains | Debian | 0.2.0 | 44.57 | 30.0 | 269.0 / 0.0 | 2,052.0 | -0.22% |
| Chains | Plan | 0.1.5 | 136.02 | 125.0 | 324.5 / 0.0 | 3,160.0 | — |
| Chains | Plan | 0.2.0 | 134.64 | 120.0 | 323.0 / 0.0 | 2,054.0 | -1.02% |
| Chains | Transactional, quiet | 0.1.5 | 1,262.16 | 995.0 | 230.5 / 0.0 | 3,160.0 | — |
| Chains | Transactional, quiet | 0.2.0 | 1,256.64 | 1,010.0 | 228.5 / 0.0 | 2,592.0 | -0.44% |
| Chains | Selected | 0.1.5 | 1,602.86 | 1,460.0 | 488.0 / 0.0 | 4,172.0 | — |
| Chains | Selected | 0.2.0 | 1,594.48 | 1,380.0 | 487.0 / 0.0 | 3,080.0 | -0.52% |
| Many hunks | JSON | 0.1.5 | 199.58 | 190.0 | 12,079.0 / 0.0 | 50,254.0 | — |
| Many hunks | JSON | 0.2.0 | 196.48 | 180.0 | 12,079.0 / 0.0 | 49,186.0 | -1.56% |
| Many hunks | Debian | 0.1.5 | 202.72 | 180.0 | 12,103.0 / 0.0 | 49,736.0 | — |
| Many hunks | Debian | 0.2.0 | 197.59 | 180.0 | 12,102.5 / 0.0 | 49,160.0 | -2.53% |
| Many hunks | Plan | 0.1.5 | 549.36 | 535.0 | 23,807.5 / 0.0 | 97,368.0 | — |
| Many hunks | Plan | 0.2.0 | 554.79 | 535.0 | 23,802.5 / 0.0 | 96,290.0 | +0.99% |
| Many hunks | Transactional, quiet | 0.1.5 | 1,239.87 | 740.0 | 462.5 / 0.0 | 4,184.0 | — |
| Many hunks | Transactional, quiet | 0.2.0 | 1,194.36 | 735.0 | 475.0 / 0.0 | 3,592.0 | -3.67% |
| Many hunks | Selected | 0.1.5 | 2,183.76 | 1,705.0 | 23,945.0 / 0.0 | 97,336.0 | — |
| Many hunks | Selected | 0.2.0 | 2,191.00 | 1,695.0 | 23,940.5 / 0.0 | 97,284.0 | +0.33% |

On 0.2.0, planning took 2.52×, 2.97×, 2.82×
the elapsed time of a JSON check for Independent, Chains and Many hunks,
respectively. Selected push took 1.39×, 1.27×, 1.83×
the time of quiet transactional push. This includes printing file names.

We repeated the comparison with progress enabled for both commands,
again using four elapsed pairs and two resource pairs per command:
`bquilt --quilt push -a --transactional` and
`bquilt --quilt push -a --refresh-only PATCH`. The nonblank progress
lines matched. The corresponding ratios were
1.37×, 1.27×, 1.79×. These were
separate runs, so differences between ratios cannot be attributed
solely to progress output.

| Series | Command | Build | Elapsed (ms) | CPU (ms) | Minor / major faults | Peak KiB | Change vs 0.1.5 |
|---|---|---|---:|---:|---:|---:|---:|
| Independent | Transactional, progress | 0.1.5 | 1,308.43 | 1,030.0 | 273.0 / 0.0 | 3,154.0 | — |
| Independent | Transactional, progress | 0.2.0 | 1,321.15 | 1,000.0 | 270.0 / 0.0 | 2,568.0 | +0.97% |
| Independent | Selected, progress | 0.1.5 | 1,803.65 | 1,480.0 | 9,357.0 / 0.0 | 40,024.0 | — |
| Independent | Selected, progress | 0.2.0 | 1,813.12 | 1,480.0 | 9,352.5 / 0.0 | 39,460.0 | +0.53% |
| Chains | Transactional, progress | 0.1.5 | 1,271.37 | 1,040.0 | 230.5 / 0.0 | 3,154.0 | — |
| Chains | Transactional, progress | 0.2.0 | 1,248.62 | 1,035.0 | 228.5 / 0.0 | 2,564.0 | -1.79% |
| Chains | Selected, progress | 0.1.5 | 1,605.77 | 1,380.0 | 490.0 / 0.0 | 4,178.0 | — |
| Chains | Selected, progress | 0.2.0 | 1,586.16 | 1,310.0 | 486.0 / 0.0 | 3,640.0 | -1.22% |
| Many hunks | Transactional, progress | 0.1.5 | 1,225.98 | 755.0 | 478.0 / 0.0 | 4,152.0 | — |
| Many hunks | Transactional, progress | 0.2.0 | 1,215.73 | 730.0 | 475.5 / 0.0 | 3,616.0 | -0.84% |
| Many hunks | Selected, progress | 0.1.5 | 2,177.31 | 1,730.0 | 23,961.5 / 0.0 | 97,336.0 | — |
| Many hunks | Selected, progress | 0.2.0 | 2,172.87 | 1,705.0 | 23,939.5 / 0.0 | 97,288.0 | -0.20% |
