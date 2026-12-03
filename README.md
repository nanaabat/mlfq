# MLFQ scheduler simulator

A small C simulator of a three-level **multi-level feedback queue (MLFQ)** CPU scheduler, plus a Python helper that turns a scheduling trace into JSON.

## How MLFQ scheduling works

MLFQ tries to favor short, interactive jobs without knowing their length in advance. It keeps several ready queues:

- A new job enters the **highest-priority queue**.
- The scheduler always runs a job from the highest queue that has work.
- Each queue has a **time slice**. Higher queues use a short slice so an interactive job can finish, or at least get a quick response. Lower queues use a longer slice so a CPU-bound job runs with fewer switches.
- If a job uses its whole slice, it is **demoted** one queue. If it finishes or blocks first, it stays at that priority. That is the feedback: recent CPU use lowers the job's priority.

A long job would otherwise sink to the bottom and stay there while new short jobs keep arriving. A **priority boost** fixes that starvation. Every so often the scheduler moves every job back to the top queue, so each one gets another short slice. Jobs that are still short finish up high. Jobs that keep using the CPU fall again.

## What this program does

`multilevel.c` reads an interactive workload and runs it through three queues. Up to 10 processes are accepted. Each process is numbered from 1 in the order you type it, then the list is sorted by arrival time. Every process starts in queue 1.

| Queue | Rule | Time slice |
| --- | --- | --- |
| 1 (highest) | Run the job. If the burst fits in the slice, the job finishes here. Otherwise it is demoted with the leftover burst. | 4 |
| 2 | Same rule, with a longer slice. | 8 |
| 3 (lowest) | First-come, first-served on whatever burst is left. | none (runs until done) |

The clock starts at the earliest arrival. The program drains queue 1, then queue 2, then queue 3. For a job that finishes in a queue it prints:

- **Response time** — clock when the job was placed on that queue, minus its arrival. A later demotion overwrites this value, so a job that reaches queue 3 reports the clock at the queue-2 handoff.
- **Turnaround time** — completion time minus arrival.
- **Waiting time** — turnaround minus the burst stored on that queue entry. After a demotion that stored burst is the remainder, so the printed wait is larger than turnaround minus the original burst.

A periodic priority boost is the rule described above. This simulator leaves each job in the queue where it finished or was last demoted. The contributor notes cover a boost, and how the printed response and waiting times are defined.

## Build and run

You need `gcc`, `make`, and Python 3 (the helper only).

```bash
make          # gcc -Wall -Wextra -std=c11 -o multilevel multilevel.c
make test     # sample workload must match sample_output.txt
make sample   # print the same run on the terminal
./multilevel  # type a workload yourself
make clean
```

At the prompts, enter the process count, then an arrival time and a burst time for each process. Counts outside 1..10 are rejected.

`sample_input.txt` is the checked-in workload:

| Process | Arrival | Burst | Path |
| --- | --- | --- | --- |
| 1 | 0 | 3 | Finishes in queue 1 |
| 2 | 0 | 6 | 4 time units in queue 1, remaining 2 finishes in queue 2 |
| 3 | 1 | 20 | 4 in queue 1, 8 in queue 2, remaining 8 finishes in queue 3 |

Redirect it yourself with `./multilevel < sample_input.txt`.

### Python trace helper

`send_job_data.py` reads a trace on stdin and serves it once as JSON on port 65432. `test.txt` documents the line format: `TIME PROCESS-ID PRIORITY`. A process id of `-1` means the CPU is idle. Times are when that process starts; it runs until the next line.

```bash
python3 send_job_data.py < test.txt
# in another shell, before the one-shot server exits:
curl -s http://127.0.0.1:65432/data.txt
```

A real run of that example returns:

```json
{"Jobs": [0, 1, 2, -1, 3], "Sizes": [1.0, 1.0, 2.0, 0.5, 3.5], "Prios": [1, 0, 1, 1, 0]}
```

`Jobs` are process ids, `Sizes` are how long each stretch lasts, and `Prios` are flipped so a larger number is a higher queue. The C program prints the text report in the next section. This helper reads the trace format on its own. It exits after the first `GET /data.txt`. If port 65432 is already taken it reports the conflict and returns.

## Sample output

This is stdout from `make sample` (`./multilevel < sample_input.txt`). Typed input is not echoed:

```
Enter the number of process: 
Arrival Time of Process 1: Burst Time of Process 1: 
Arrival Time of Process 2: Burst Time of Process 2: 
Arrival Time of Process 3: Burst Time of Process 3: 
Processes
Process_id: 1
Arrival Time: 0
Burst Time: 3
Response Time: 0
Turnaround Time: 0
completionTime: 0

Initial Priority Queue
Process_id: 1
Arrival Time: 0
Burst Time: 3
Response Time: 0
Turnaround Time: 0
completionTime: 0

Processes
Process_id: 2
Arrival Time: 0
Burst Time: 6
Response Time: 0
Turnaround Time: 0
completionTime: 0

Initial Priority Queue
Process_id: 2
Arrival Time: 0
Burst Time: 6
Response Time: 0
Turnaround Time: 0
completionTime: 0

Processes
Process_id: 3
Arrival Time: 1
Burst Time: 20
Response Time: 0
Turnaround Time: 0
completionTime: 0

Initial Priority Queue
Process_id: 3
Arrival Time: 1
Burst Time: 20
Response Time: 0
Turnaround Time: 0
completionTime: 0

After Priority Queue
Process_id: 1
Arrival Time: 0
Burst Time: 3
Response Time: 0
Turnaround Time: 3
Waiting Time: 0
completionTime: 3

Initial Priority Queue Two
Process_id: 2
Arrival Time: 0
Burst Time: 2
Response Time: 3
Turnaround Time: 0
Waiting Time: 0
completionTime: 0

Initial Priority Queue Two
Process_id: 3
Arrival Time: 1
Burst Time: 16
Response Time: 6
Turnaround Time: 0
Waiting Time: 0
completionTime: 0

After Priority Queue Two
Process_id: 2
Arrival Time: 0
Burst Time: 2
Response Time: 3
Turnaround Time: 13
Waiting Time: 11
completionTime: 13

Initial Priority Queue Three
Process_id: 3
Arrival Time: 1
Burst Time: 8
Response Time: 12
Turnaround Time: 0
Waiting Time: 0
completionTime: 0

After Priority Queue Three
Process_id: 3
Arrival Time: 1
Burst Time: 8
Response Time: 12
Turnaround Time: 28
Waiting Time: 20
completionTime: 29
```

Reading the finished jobs: process 1 completes at time 3 with no wait. Process 2 first runs at time 3 (response 3), is demoted with 2 time units left, and completes at time 13. Process 3 reaches queue 3 with 8 time units left and completes at time 29.

## Ideas for contributors

- **Priority boost.** After a fixed interval, move every unfinished job back to queue 1. A stream of short jobs otherwise leaves a long job in queue 3 for the rest of the run.
- **Schedule the highest queue that has work.** The program finishes the queue-1 pass, then the queue-2 pass, then queue 3. An arrival during a lower pass waits until that pass ends. Stepping the clock one slice at a time, and picking the highest non-empty queue, matches the usual MLFQ rule.
- **Idle time.** If the next arrival is still in the future, advance the clock to that arrival and record an idle stretch (process id `-1` in the trace format). The clock currently only moves when a job runs, so a late arrival can be given a negative response time.
- **Metrics from the original burst and the first dispatch.** Keep the burst the user typed, and remember the first time the job ran. Use those for waiting time (turnaround minus original burst) and response time (first dispatch minus arrival), including jobs that fall to queue 3.
- **Emit a trace.** Print `TIME PROCESS-ID PRIORITY` lines, including a final line for the time the simulation ends, so `send_job_data.py` can plot a run of this scheduler. `test.txt` is an example of that format.
- **A page for the helper.** The helper serves `/data.txt` and then exits. A small HTML page that fetches that JSON would complete the plotting path described in `test.txt`.
- **More workloads.** Cases worth pinning in `sample_output.txt`-style checks: every job shorter than 4, several jobs that all reach queue 3, and two jobs with the same arrival time.
