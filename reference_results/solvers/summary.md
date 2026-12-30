# Back ends on one compiled model (kg_full, 110 profiles)

| Measure | highs | cbc | cpsat | jaya |
| --- | --- | --- | --- | --- |
| profiles | 110 | 110 | 110 | 110 |
| planned, rule-feasible | 80 | 75 | 79 | 74 |
| no plan, rule-feasible | 0 | 5 | 1 | 6 |
| plans breaking a gold rule (ext) | 0 | 0 | 0 | 0 |
| energy band missed | 0 | 0 | 0 | 0 |
| flagged infeasible / expected | 30/30 | 30/30 | 30/30 | 19/30 |
| same status as HiGHS | 110 | 105 | 109 | 74 |
| same correction set as HiGHS | 30/30 | 30/30 | 25/30 | 0/30 |
| correction set = brute-force minimum | 30/30 | 30/30 | 28/30 | 0/30 |
| same adequacy Phi1 as HiGHS (1 %) | 80/80 | 73/75 | 73/79 | 15/74 |
| mean Phi1 minus HiGHS | 0.000 | 0.000 | 0.041 | 0.606 |
| stage 1 proven (adequacy, or minimum correction set) | 109/110 | 103/105 | 87/109 | — |
| stage 2 proven (preferences, or minimum relaxation) | 108/110 | 101/105 | 100/109 | — |
| stage 3 proven (cost tie-break) | 81/110 | 64/105 | 34/109 | — |
| same Phi1 as HiGHS where stages 1-2 are proven in both | 79/79 | 72/72 | 70/70 | — |
| all stages proven, runs with a plan | 80/110 | 64/105 | 31/109 | 0/74 |
| median solve s | 6.2 | 39.2 | 121.5 | 90.1 |
| 90th pct solve s | 132.8 | 166.4 | 213.5 | 90.1 |
| mean cost (planned, rule-feasible) | 8.60 | 8.30 | 8.44 | 10.94 |

Jaya runs one weighted objective for the whole time limit and cannot repair (no minimality certificate); its plans are scored only by the independent checker.
