# Substitute similarity

`scripts/build_substitutes.py` computes `data/substitutes.csv` from `foods.csv`, `food_classes.csv`,
`allergens.csv` and `food_ingredients.csv`, deterministically.

```bash
poetry run python scripts/build_substitutes.py [--k 3] [--min-sim 0.5] [--dry-run]
```

## State of the committed table

The committed table (853 links, 291 foods) was built when the food list had 300 foods. It has **not**
been rebuilt for the 51 foods added afterwards, so those have no substitute. Rebuilding gives 1,000
links covering 341 of 351 foods. The reference results were produced with the committed table;
rebuilding it can change plans for people whose preferred foods are excluded.

## Method

For an excluded food *f* and a candidate *g*:

    sim(f,g) = 0.50 * S_nut + 0.30 * S_cls + 0.10 * S_slot + 0.10 * S_serv

| Term | Definition | Why |
|---|---|---|
| S_nut | `exp(-d)`; d is the weighted RMS distance between z-scored `log1p` per-100 g values of 14 nutrients (energy, protein, carbohydrate, fat, saturated fat, fibre, sugar, sodium, potassium, phosphorus, calcium, iron, vitamin K, vitamin D). Energy, protein, carbohydrate and fat have weight 2, the others 1. | A substitute should keep the nutrient profile that the plan relies on. |
| S_cls | Wu-Palmer similarity in the food-class tree: `2*depth(LCA) / (depth(f)+depth(g))`, root depth 1. | Keeps a swap inside a food category. |
| S_slot | Jaccard overlap of the meal slots. | A breakfast food should not replace a dinner-only food. |
| S_serv | `min/max` of energy per serving. | Plans use whole servings. |

**Hard filters** (a candidate is dropped):

1. `g = f`.
2. The allergen tags of *f* and *g*, expanded to all ancestors in the allergen hierarchy, overlap.
   Composite foods take the union of the tags of their ingredients.
3. A composite food is paired only with a composite food.
4. No shared meal slot.
5. *f* and *g* are linked by `HAS_INGREDIENT`.

Per food, the top 3 candidates with similarity of at least 0.5 are kept, rounded to two decimals; ties
are broken by food id. The compiler uses the most similar substitute that is not itself excluded.

## Limits

- The weights, the number of candidates and the threshold are design choices. They have not been tuned
  or validated against expert judgement.
- Some matches cross food categories when the class tree has no close neighbour (for example egg to
  canned tuna).
- Only the recorded allergen tags are used. Cross-reactivity outside the allergen hierarchy (for
  example peanut and tree nut) is not modelled.
- The scalability pools have no substitute table.
