# Gold standard

The independent checker (`src/kgdiet/verify.py`, class `Gold`) scores plans in two modes.

| Mode | Exclusions (allergy, diet, drug, condition) | Quantitative rules |
|---|---|---|
| `legacy` | The graph's tables in `data/`, re-read with separate code (consistency check only) | `data/condition_rules.csv`, `data/drug_rules.csv` |
| `external` | FoodOn classes (`foodon_rules.csv`, `foodon_closure.csv`) over the ingredient closure | `gold_reference.csv`, combined per profile by the procedure below |

## gold_reference.csv

One row per source statement: `gold_id, scope, rank, nutrient_id, sense, value, unit, basis, applies,
overrides, source, version, statement, quote, url, procedure_step, verified, note`.

Combining procedure (`Gold.resolve_reference` and `Gold._reference_rules`):

1. general values (`rank=general`; DRI upper levels are applied from `data/dri.csv` as non-semantic checks);
2. disease-specific rows (`rank=disease`) for each condition of the profile;
3. combination rows (`rank=combination`, scope `a+b`) whose conditions are all present replace the rows
   named in `overrides`;
4. otherwise the strictest bound per property, sense and basis.

`sense` = `min`, `max` and `range` (value `lo-hi`) are checked; `advice`, `target`, `alternative`
(equal-rank disagreement) and `none` are never checked. `applies` holds tests on sex and age
(`sex=F;age>=51`; `not(...)` negates a group).

`verified`: `yes` (checked against the full source text, quote verbatim), `secondary` (from a secondary
source) or `derived` (computed from other rows). Runs report, per profile, the applied gold rows that
are not `yes` (`unverified_gold_rows` in `runs.csv`).

## FoodOn version and closure

- Ontology: FoodOn release 2026-09-20
  (`owl:versionIRI` http://purl.obolibrary.org/obo/foodon/releases/2026-09-20/foodon.owl), saved as
  `data/foodkg/foodon.owl` (not in git). FoodOn is published under CC BY 4.0.
- `foodon_closure.csv` (4,234 rows) is built with
  `python scripts/build_foodon_closure.py --owl data/foodkg/foodon.owl`.
- rdflib may print "Failed to convert Literal" warnings for malformed dates in FoodOn; they do not
  affect subclass links.

## Known gaps

The gold standard misses some exclusions that the graph makes, so the violation rates of the weaker
systems are lower bounds: flour tortilla (G229; FoodOn "tortilla" is not under wheat), spinach
spaghetti (G219), soy sauce with wheat (G227) and the three dishes containing it (C29, C30, C47), rye
bread for coeliac disease (F57), ostrich for vegetarian, vegan and Jain diets (G149), and peas with
carrots or onions for the Jain diet (G188, G189). It over-excludes taro leaves for the Jain diet (G132).

For potassium in hypertension, the gold standard records only the 3,500 mg floor of the AHA/ACC 2025
range of 3,500 to 5,000 mg per day; the graph also enforces the 5,000 mg upper end.
