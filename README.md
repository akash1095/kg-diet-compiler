# kg-diet-compiler

A compiler from a food knowledge graph to an optimisation model for personalised diet planning.

The rules that apply to a person (allergies, diet pattern, medical conditions, drugs, life stage and
their own targets) are read from the graph and turned into constraints of a mixed-integer model. Any
exact solver can then solve that model. Every constraint keeps the graph path and source statement
that produced it, so a plan can be explained, and when rules conflict the smallest set of source
statements to relax is found.

```
JSON profile -> graph queries -> constraint compiler (M1-M12) -> solver-neutral model
             -> HiGHS / CBC / CP-SAT (Jaya as a heuristic contrast)
             -> plan + explanations from provenance -> independent gold-standard check
```

No language model is used anywhere. This is research software, **not medical advice**.

## Contents

1. [Installation](#installation)
2. [Quick start](#quick-start)
3. [Repository layout](#repository-layout)
4. [Data](#data)
5. [Method](#method)
6. [Benchmark](#benchmark)
7. [Reproducing the experiments](#reproducing-the-experiments)
8. [Neo4j (optional)](#neo4j-optional)
9. [Limitations](#limitations)
10. [Citation and licence](#citation-and-licence)

## Installation

Requirements: **Python 3.13** and [Poetry](https://python-poetry.org/) 2.x. Docker is needed only for
the optional Neo4j backend.

```bash
git clone https://github.com/akash1095/kg-diet-compiler.git
cd kg-diet-compiler
poetry env use 3.13
poetry install
poetry run pytest
```

The Neo4j parity tests are skipped when no server is running. When a server is running they
**replace its graph** with the one built from `data/`.

The solvers come with the Python packages: HiGHS (`highspy`), CBC (bundled with PuLP 2.x; PuLP 3
does not ship it) and CP-SAT (`ortools`).

The commands in this file work on Linux, macOS and Windows; where the shells differ, both forms are given.
On Apple Silicon Macs, the CBC binary bundled with PuLP is built for Intel, so it needs Rosetta 2
(`softwareupdate --install-rosetta`).

## Quick start

Plan one day for a person with type 2 diabetes, hypertension and a tree-nut allergy:

```bash
poetry run kgdiet solve profiles/examples/p07_t2dm_htn_treenut.json
```

The output lists the meals, the daily totals, the reason for every constraint with its source, and
the verdict of the independent checker.

```bash
poetry run kgdiet solve profiles/examples/p10_htn_ckd3_conflict.json   # conflicting rules and their repair
poetry run kgdiet solve profiles/examples/p03_tree_nut_allergy.json --no-hierarchy   # what is missed without the graph closure
poetry run kgdiet solve profiles/examples/p07_t2dm_htn_treenut.json --solver cpsat --json
poetry run kgdiet stats                                                 # size of the graph
```

A profile is a small JSON file; the fields are documented on `UserSpec` in
[src/kgdiet/spec.py](src/kgdiet/spec.py).

## Repository layout

| Path | Content |
| --- | --- |
| `src/kgdiet/kg.py`, `neo4j_kg.py` | Knowledge graph: in-memory and Neo4j backends |
| `src/kgdiet/spec.py` | Profile schema and validation |
| `src/kgdiet/compiler.py` | Mapping rules M1-M12, unit conversion, merging, provenance |
| `src/kgdiet/lp.py`, `backends.py` | Solver-neutral linear model and the four back ends |
| `src/kgdiet/model.py` | Lexicographic planning model, conflict repair, frontier |
| `src/kgdiet/verify.py` | Independent gold-standard checker (shares no query code with the compiler) |
| `src/kgdiet/experiment.py`, `stats.py` | Ablation runner, metrics, statistical tests |
| `src/kgdiet/explain.py`, `cli.py` | Explanations and command line |
| `cypher/` | Neo4j query templates, exploration queries, stylesheet |
| `data/` | Knowledge-graph tables; `data/gold/` holds the gold standard |
| `profiles/benchmark/` | The 110 benchmark profiles and their coverage report |
| `profiles/frontier/` | Four profiles for the cost-adequacy frontier |
| `profiles/examples/` | Eleven hand-written profiles for demonstration and tests |
| `scripts/` | Data builds, benchmark generator, experiment runner |
| `reference_results/` | Saved results to compare a new run against |
| `results/` | Output of new runs (ignored by git) |
| `docs/` | [Benchmark design](docs/benchmark.md), [substitute similarity](docs/substitutes.md) |

## Data

The CSV files in `data/` are the source of truth for the graph.

| Part | Size |
| --- | --- |
| Foods | 351, with 15 nutrients, classes, allergen tags and meal slots |
| Ingredient links of composite foods | 234 |
| Food classes / allergens | 28 / 23 |
| Conditions / drugs / diet patterns / life stages | 11 / 30 / 3 / 8 |
| Condition rules / drug rules | 51 / 50 |
| Gold-standard rows | 45 (40 checked against the full source text, 3 from secondary sources, 2 derived) |

### Sources

| Data | Source |
| --- | --- |
| Nutrients | USDA FoodData Central, SR Legacy (April 2018). 287 of 5,265 values are not reported there and are imputed; see `data/nutrient_provenance.csv` |
| Prices | USDA Economic Research Service, Purchase to Plate National Average Prices 2017/2018 (US averages) |
| Food ontology for the gold standard | FoodOn, release 2026-09-20 (CC BY 4.0) |
| Reference intakes and energy equations | National Academies (DRI; NASEM 2023) |
| Clinical rules | Published guidelines; each row names its source, statement number and quote |

### Verification status

The rule tables and ingredient links carry a `status` column. The food-to-FoodOn mapping
(`data/foodon_map.csv`) and the FoodOn exclusion rules (`data/gold/foodon_rules.csv`) were drafted by authors using published clinical guidelines and drug labels, and no independent verification is recorded for them. The energy-equation
coefficients (`data/nasem_energy.csv`) have not been re-checked against the report. The vegetarian and
vegan diet rules are quoted from the abstract of the position paper; the Jain rules rest on a secondary
source and are marked `secondary-to-verify`. Known
differences between the graph and the gold standard are listed in
[data/gold/README.md](data/gold/README.md).

### Rebuilding derived data

Only needed after editing the tables. The committed files are the ones used for the reference results.
`data/substitutes.csv` predates the last 51 foods, so rebuilding it changes the data; see
[docs/substitutes.md](docs/substitutes.md) before running the first command.

```bash
poetry run python scripts/build_substitutes.py          # data/substitutes.csv
poetry run python scripts/build_foodon_closure.py       # data/gold/foodon_closure.csv
poetry run python scripts/audit_tags.py                 # disagreements between graph and FoodOn
poetry run python scripts/import_usda.py --fdc-dir <SR Legacy folder>
```

`build_foodon_closure.py` needs `data/foodkg/foodon.owl` from the FoodOn release
[2026-09-20](http://purl.obolibrary.org/obo/foodon/releases/2026-09-20/foodon.owl).

## Method

| Rule | Graph pattern | Constraint |
| --- | --- | --- |
| M1 | Profile | Energy band, the person's nutrient targets, largest number of foods |
| M2 | `HAS_ALLERGY`, `SUBCLASS_OF*0..`, `HAS_ALLERGEN`, `HAS_INGREDIENT` | Exclude food |
| M3 | `FOLLOWS` or `HAS_CONDITION`, `FORBIDS`, `SUBCLASS_OF*0..`, `IS_A` | Exclude food class |
| M4 | `TAKES`, `AVOID` | Exclude (high severity) or penalise |
| M5 | `LIMITS` / `REQUIRES` (per day, per kg) | Nutrient bound |
| M6 | `LIMITS` (% of energy) | Linear row relative to energy |
| M7 | `REQUIRES` (per 1,000 kcal) | Linear row relative to energy |
| M8 | Floor and ceiling from one statement; `STABLE` | Two-sided range |
| M9 | DRI reference intake; `TARGETS` | Soft goal |
| M10 | DRI upper level | Upper bound |
| M11 | `SUITABLE_FOR`, meal slots | Variables per meal and energy shares |
| M12 | `SUBSTITUTE_FOR`; elastic slack | Substitutes for excluded favourites; conflict repair |

Rules can carry `only_if` and `except_if` conditions (for example, the protein range of chronic
kidney disease is replaced for people on dialysis). `ADVISES` statements are reported to the user and
never compiled.

**Objective.** Lexicographic: first the smallest shortfall from the reference intakes, then food
preferences, then cost as a tie-break.

**Repair.** If no plan satisfies all rules, the fewest source statements to relax are found, then the
best plan among those minimal repairs. Exclusions and the energy band are never relaxed.

## Benchmark

110 synthetic profiles in `profiles/benchmark/`, generated with seed 6. The design is described in
[docs/benchmark.md](docs/benchmark.md).

| Tier | Profiles | Content |
| --- | --- | --- |
| T1 | 8 | One per life stage, no rules |
| T2 | 30 | One attribute |
| T3 | 42 | Interacting conditions, drugs and exclusions |
| T4 | 10 | A request that contradicts a guideline rule |
| T4-G | 10 | Two source statements disagree |
| T4-S | 10 | Compatible on paper, but no plan exists over the food pool |

**Use the committed profiles** to reproduce the results. To check the generator, write to another
folder and compare:

```bash
poetry run python scripts/make_benchmark.py --out results/benchmark_check --seed 6
```

`--out` deletes the JSON files already in that folder. The seed fixes the random draws.
T4-S is found by search under solver time limits, so which candidates are kept can change with
machine speed.

## Reproducing the experiments

All experiments read the graph from the CSV files; Neo4j is not needed.

### 1. Build the scalability food pools (once)

Download the **SR Legacy, April 2018, CSV** archive from
[FoodData Central](https://fdc.nal.usda.gov/download-datasets.html) and extract it so that this file
exists:

```
data/FoodData_Central_sr_legacy_food_csv_2018-04/FoodData_Central_sr_legacy_food_csv_2018-04/food.csv
```

Then:

```bash
poetry run python scripts/build_scale_pools.py      # -> data_scale/n50, n500, n2000, all
```

These pools are for timing only: their tags and prices are rough.

### 2. Run everything

**Linux and macOS** (also Git Bash on Windows):

```bash
bash scripts/run_all.sh                      # 9 parallel jobs, output in results/
bash scripts/run_all.sh 2 results/run2       # choose the number of jobs and the output folder
```

**Windows** (PowerShell):

```powershell
powershell -ExecutionPolicy Bypass -File scripts\run_all.ps1
powershell -ExecutionPolicy Bypass -File scripts\run_all.ps1 -Jobs 2 -Out results\run2
```

Both scripts run `ladder`, `solvers`, `sensitivity`, `scale` and `pareto` in turn and log to
`run_all.log` in the output folder. A failed step does not stop the ones after it. The full run took
about 3 hours 10 minutes for the reference results.

### 3. Or run one experiment at a time

Linux and macOS:

```bash
export KGDIET_BACKEND=memory PYTHONPATH=src
poetry run python scripts/run_all.py ladder --jobs 9
```

Windows (PowerShell):

```powershell
$env:KGDIET_BACKEND="memory"; $env:PYTHONPATH="src"
poetry run python scripts\run_all.py ladder --jobs 9
```

| Command part | Question | Output in `results/` | Reference time |
| --- | --- | --- | --- |
| `ladder` | Which knowledge matters? Five systems and the strict model on all profiles | `ladder/runs.csv`, `summary.md` | 46 min |
| `solvers` | Do different solvers agree on the same compiled model? | `solvers/runs.csv`, `summary.md` | 75 min |
| `sensitivity` | How does the objective setting change the plans? | `sensitivity/runs.csv`, `summary.md` | 32 min |
| `scale` | Compile and solve time from 50 to 6,495 foods | `scale/runs.csv`, `summary.md` | 27 min |
| `pareto` | Cost against adequacy for four profiles | `pareto/frontier.csv` | 10 min |

`rescore` recomputes the scores of `ladder`, `sensitivity` and `solvers` from the saved plans,
without planning again.

The systems of the ladder:

| System | Knowledge used |
| --- | --- |
| `nutrient_table` | Allergen tags, reference intakes and energy only |
| `flat_table` | All rules as a flat table: no class or ingredient closure, no `only_if` / `except_if` |
| `kg_no_hierarchy` | Full rules without the closure |
| `kg_no_context` | Closure, but `only_if` / `except_if` ignored |
| `kg_full` | Everything, with repair |
| `strict_milp` | `kg_full` without repair |

### 4. Compare with the reference results

```bash
git diff --no-index reference_results/ladder/summary.md results/ladder/summary.md
```

Gold standard, rule-feasible profiles:

| System | Plans breaking a gold rule | Rule F1 |
| --- | --- | --- |
| `nutrient_table` | 71.2 % | 0.345 |
| `flat_table` | 59.5 % | 0.538 |
| `kg_no_hierarchy` | 57.5 % | 0.567 |
| `kg_no_context` | 6.2 % | 0.961 |
| `kg_full` | 0.0 % | 0.989 |

`kg_full` flags all 30 conflict profiles and none of the 80 rule-feasible ones.

**Should match:** which profiles are flagged as conflicts, rule precision, recall and F1, and no gold
violations by `kg_full`.

**Can differ with machine speed and load:** solve times, how many stages are proven optimal within
the time limit (90 s per stage, 120 s for the cost stage, one thread per solve), the number of runs
with no plan, and, where a solve stopped at the limit, the plan itself and therefore its violation
counts.

## Neo4j (optional)

The same queries can run against Neo4j, which is useful for exploring the graph.

```bash
cp .env.example .env              # set NEO4J_PASSWORD
docker compose up -d              # Browser at http://localhost:7481, Bolt at 7694
poetry run kgdiet neo4j-load      # build the graph from data/*.csv (rerun after data changes)
poetry run kgdiet --backend neo4j solve profiles/examples/p07_t2dm_htn_treenut.json
```

Set `KGDIET_BACKEND=neo4j` to make it the default. In the Neo4j Browser, drag `cypher/style.grass`
onto the window and paste queries from `cypher/explore.cypher`. The experiments were run with the
in-memory backend. `tests/test_neo4j_backend.py` checks that both backends agree; the queries for
drug advice have not been checked against a live server.

## Limitations

- Profiles are synthetic combinations chosen to cover the rules. Whether a drug suits a condition is
  not modelled, beyond MAOI combinations and pregnancy contraindications.
- The gold standard tests faithful compilation of the cited rules. It is not clinical validation.
- The gold standard misses some exclusions the graph makes, so violation rates of the weaker systems
  are lower bounds.
- Prices are US national averages. Servings have fixed sizes and plans cover a single day.
- The cost stage is a tie-break and is often not proven optimal.

## Citation and licence

If you use this software, please cite it; see [CITATION.cff](CITATION.cff).

- Code: MIT, see [LICENSE](LICENSE).
- The data tables, profiles and reference results compiled for this project: CC BY 4.0, see
  [LICENSE-DATA](LICENSE-DATA).
- Third-party material keeps its own terms: USDA data (public domain), FoodOn (CC BY 4.0), and the
  quotations from clinical guidelines, which remain the property of their publishers.
