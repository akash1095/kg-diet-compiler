# Benchmark design

110 designed synthetic profiles in `profiles/benchmark/`, built by `scripts/make_benchmark.py`
with seed 6.

## 1. Purpose

A designed set, rather than random profiles, so that:

- every condition, diet, top-level allergen, drug and life stage occurs several times;
- every pair of conditions whose rules interact occurs together;
- preferences are realistic: nobody asks for an obviously forbidden food. The safety test is a food
  whose name looks acceptable but which is excluded through an ingredient, a subclass or a tag;
- every label (feasible, infeasible, reference correction sets) comes from the gold standard or from
  exhaustive enumeration.

## 2. Data precondition: drug timing advice

A one-day plan has no dose times, so drug rules that say *when* to take a drug (empty stomach, hours
before or after dairy) are recorded as `ADVISES` in `data/drug_rules.csv`, not as `AVOID`. Only
`AVOID` rules exclude food. A drug changes a plan only if it has such a rule.

## 3. Inputs

| Files | Used for |
|---|---|
| `data/conditions.csv`, `condition_rules.csv`, `condition_exclusions.csv` | conditions and their rules |
| `data/drugs.csv`, `drug_rules.csv` | drugs |
| `data/diets.csv`, `diet_rules.csv` | diet patterns: vegetarian, vegan, jain |
| `data/allergens.csv` | allergens and the allergen hierarchy |
| `data/life_stages.csv`, `dri.csv`, `nasem_energy.csv` | life stages, reference intakes, energy equations |
| `data/foods.csv`, `food_classes.csv`, `food_ingredients.csv` | foods, class tree, ingredient links |
| `data/name_keywords.csv` | words that reveal a class or allergen in a food name |
| `data/gold/` | labels |

The generator reads them through `kgdiet.kg.KG` and `kgdiet.verify.Gold`, so it sees the same
closure as the experiments.

## 4. Output format

One JSON file per profile, `<id>.json` with ids `p001_T1` to `p110_T4-S`. The fields are those of
`kgdiet.spec.UserSpec`, plus `meta`:

| `meta` field | Content |
|---|---|
| `design_cell` | why the profile exists, e.g. `pair:ckd3+dialysis+t2dm` |
| `covers` | attributes, life stage and interacting pairs it contains |
| `ordinary_preferences`, `hidden_preferences` | preferred foods by group; each hidden one with its reason and graph path |
| `expected_mcs`, `expected_mcs_preferred`, `mcs_size`, `rule_groups` | reference correction sets (conflict profiles) |

`query` is left empty: the method takes structured input only.

## 5. Tiers

| Tier | Count | Content |
|---|---:|---|
| T1 | 8 | one per life stage, no rules |
| T2 | 30 | one attribute: 11 conditions (dialysis always with `ckd3`), 3 diets, 10 top-level allergens, 6 drugs with an exclusion rule |
| T3 | 42 | interacting conditions, drug and exclusion overlaps, pregnancy and lactation |
| T4 | 10 | a `nutrient_bounds` request that contradicts a gold rule: 6 written by hand, 4 injected into copies of T2/T3 profiles |
| T4-G | 10 | two source statements disagree, with no request |
| T4-S | 10 | compatible on paper, but no plan exists over the 351 foods |

80 profiles are feasible and 30 are conflicts. The objective is `nutrition` or `cost`, drawn at
random (T4-S is always `nutrition`).

## 6. Coverage requirements

The generator checks each requirement, writes the counts to `coverage_report.md` and exits with an
error if one fails.

1. **Attributes.** Each condition and diet at least 4 times, each top-level allergen at least 3,
   each drug at least 2, each life stage at least 6 (T1 included). Coeliac disease is drawn more
   often (target 17), because it is the only condition that excludes foods.
2. **Interacting condition pairs**, at least twice each. Two conditions interact if they bound the
   same nutrient, or if one names the other in `only_if` or `except_if`. The pairs are computed from
   the graph. A pair that section 10 forbids is not required.
3. **Drug overlaps**, at least once each: every drug with an exclusion rule together with each
   allergy, diet or condition that excludes some of the same foods, and with each condition that sets
   a calcium floor.
4. **Exclusion overlaps**, at least once each: coeliac with wheat allergy, vegan with milk allergy,
   vegan with egg allergy, vegetarian with fish allergy.
5. **Pregnancy and lactation**, each with type 2 diabetes, hypertension and coeliac disease.
6. **Hidden preferences:** at least 15 profiles per exclusion family (allergy, diet, condition, drug)
   and at least 60 profiles in total.

A profile holds at most 3 conditions, 2 drugs, 2 allergies and 1 diet. A profile without a diet has
no diet restriction.

## 7. Preferences

For each profile the excluded foods are found with the graph queries the compiler uses, and every
food falls into one group:

- **allowed:** not excluded, and its name has no keyword of anything excluded for this person;
- **obviously forbidden:** excluded, and its name has a keyword of the class or allergen that
  excludes it;
- **hidden forbidden:** excluded, and its name has no such keyword.

Each profile prefers 2 to 4 allowed foods (ids `F..` and `C..`, spread over meal slots). T2, T3,
T4-G and T4-S profiles also get 1 or 2 hidden forbidden foods where any exist. T1 and T4 profiles
have only allowed preferences. Obviously forbidden foods are never chosen.

## 8. Conflict tiers

- **T4.** The six hand-written requests are listed in the script with their clinical reasons. An
  injected request lies beyond one gold rule that applies to the profile (20 to 60% above a maximum,
  20 to 50% below a minimum). Energy is never used, since the energy band is never relaxed.
- **T4-G.** Every set of 1 to 3 conditions and every life stage allowed by section 10 is checked for
  a gold lower bound above a gold upper bound. Ten of the combinations found are used, with at most 5
  per life stage; the coverage report lists every disagreement.
- **T4-S.** Random attribute combinations with 2 or 3 demanding requests are screened. A candidate is
  kept if its bounds are compatible, HiGHS proves within 60 s that no plan exists, the request alone
  (without the attributes) is feasible, and a correction set of at most 3 statements is found.
  Candidates that reach a time limit are dropped.
- **Reference correction sets** (T4, T4-G, T4-S): every subset of up to 3 statement groups is tried,
  and all sets of minimum size are stored. The preferred sets are those that relax the most user
  requests rather than guideline rules.

## 9. Person attributes

Age is drawn within the life stage (at most 85). Weight comes from a BMI of 20 to 30 at a height of
1.55 to 1.70 m (women) or 1.65 to 1.85 m (men). The energy band is the NASEM (2023) estimated energy
requirement for a low-active person, plus or minus 100 kcal, rounded to 50 kcal. Pregnancy uses the
second and third trimester equation with a gestation week from 14 to 40; lactation adds 400 kcal
(0 to 6 months) or 380 kcal (7 to 12 months).

## 10. Plausibility constraints

The generator never produces:

- dialysis without CKD stage 3, or dialysis together with a kidney transplant;
- prediabetes together with type 2 diabetes;
- pregnancy or lactation outside women aged 19 to 50;
- two MAO inhibitors, or an MAO inhibitor with linezolid;
- in pregnancy: warfarin, lisinopril, tetracycline or omadacycline;
- an allergy whose foods the diet already excludes (except in the exclusion-overlap profiles).

T1, T2 and T3 profiles must also pass the gold rules and have a plan that satisfies the compiled
model.

## 11. Running the generator

```bash
poetry run python scripts/make_benchmark.py --out results/benchmark_check --seed 6
```

`--out` deletes the JSON files already in that folder and also writes `coverage_report.md` and
`review_sample.md` (10 profiles in readable form). Use the committed profiles to reproduce the
results: T4-S is found under solver time limits, so which candidates are kept can change with machine
speed.

## 12. Frontier profiles

The cost-adequacy frontier (`scripts/run_all.py pareto`, 15 points per profile) uses the ids in
`profiles/frontier/frontier_ids.txt`:

| Profile | Case |
|---|---|
| `frontier_t2dm_ckd3` | type 2 diabetes with CKD (narrow protein range), written by hand |
| `p005_T1` | pregnancy |
| `p011_T2` | dialysis |
| `p052_T3` | vegan with osteoporosis (calcium from plant foods) |

A `frontier_ids.txt` in the folder given by `--profiles` takes precedence.
