# 🥪 The Jaffle Shop, in MetricFlow v2

A worked example of the **MetricFlow v2 semantic layer spec**, built on the familiar
[Jaffle Shop](https://github.com/dbt-labs/jaffle-shop) dataset — a fictional restaurant that sells
[jaffles](https://en.wikipedia.org/wiki/Pie_iron) and beverages.

> [!NOTE]
> **MetricFlow v2 on the dbt platform is in private preview.** This repo shows what a project
> looks like in the v2 spec. Onboarding onto the dbt platform isn't open yet, so the repo doesn't
> include setup instructions. To join the private preview, email
> [zachary.mandell@dbtlabs.com](mailto:zachary.mandell@dbtlabs.com).

## Contents

1. [Introducing MFv2 concepts](#introducing-mfv2-concepts)
2. [How the project is laid out](#how-the-project-is-laid-out)
3. [MFv1 vs MFv2, measured](#mfv1-vs-mfv2-measured)
4. [Queries worth trying](#queries-worth-trying)
5. [Modeling choices and limits](#modeling-choices-and-limits)
6. [The glossary](#the-glossary)
7. [Join the private preview](#join-the-private-preview)

## Introducing MFv2 concepts

### Three table-like concepts

MetricFlow v2 is built from three table-like things. You query all of them with SQL.

| Concept | What it is | Here |
| --- | --- | --- |
| **Dataset** | A table layered with virtual columns: `columns`, `calculations`, `relationships`. Here they read the staging models. | `orders`, `order_items`, `customers`, `products`, `supplies`, `locations`, `calendar` |
| **Entity** | A virtual wide table composed from many datasets, so one business concept can span tables and teams. | `customer` |
| **Constellation** | A virtual union of fact datasets, merged on common `roles` and queried as one table. | `sales` |

Plus **pages**: markdown published alongside the layer, so agents and BI tools get the business
context that doesn't fit on any single metric. There is one — the
[glossary](models/pages/glossary.md) — and it is about the jaffle shop, not about the spec.

### Mapping MFv1 to MFv2 concepts

The canonical mapping:

| MetricFlow v1 | MetricFlow v2 |
| --- | --- |
| Semantic model | Dataset |
| Dimension | Column, or a row-level calculation, including a window for an attribute a mart used to compute (`customer_type`) |
| Measure | Aggregate calculation |
| Entity (a join key) | Relationship |
| Metric | Constellation metric |
| `metric_time` | A constellation role |
| Saved query | `metricflow: true` model |

**"Entity" changes meaning**, which is the row most likely to trip someone up. In v1 an entity
is a join key. In v2 it is a concept assembled from several datasets, which you can query like
a wide table. v1's entities become *relationships* here; v2's `customer` entity is a different
thing that v1 had no name for.

And the concepts v2 adds, with nothing to map from in v1:

| New in v2 | What it does |
| --- | --- |
| Constellation | A curated set of metrics over several datasets, which a BI tool sees as one table |
| Fact | A dataset's entry in a constellation, saying how that dataset fills each role |
| Role | A dimension the constellation's facts share and its metrics group by; v1's `metric_time` becomes one |
| Entity, in the v2 sense | One concept assembled from several teams' datasets, with attributes and optional validity windows |
| Imports | Combine constellations into a view for an audience, choosing which fields it exposes |
| Constellation permissions | Share aggregates with groups that can't read the row-level datasets |

In this project: `sales` is the constellation, its facts are `orders`, `order_items` and
`locations`, and its roles are `ordered_at`, `ordered_on`, `customer`,
`location` and `product`. Imports and constellation permissions aren't used.

**What changed for callers.** Of v1's 23 metrics, **13 keep their name and meaning**. The rest
moved rather than vanished:

- **Eight are now query-time SQL**, because each was another metric plus a transformation:
  `food_revenue`, `drink_revenue`, `food_revenue_pct`, `drink_revenue_pct`, `lifetime_spend`,
  `lifetime_spend_pretax`, `count_lifetime_orders` and `average_order_value`. The
  [glossary](models/pages/glossary.md) shows how to write each one, and `models/rollups/`
  materialises them.
- **Two moved to dataset calculations** and are queried from `order_items` rather than `sales`:
  `cumulative_revenue` and `revenue_growth_mom`. A constellation can't hold a window at query
  grain.
- **One is new**: `subtotal`, the pre-tax figure at order grain.

`customers` keeps its name and meaning, and gains a breakdown: it is counted at each customer's
first order, so it also slices by the shop of that order. v1's customers model had no location.

Where a calculation would have collided with the column it reads, the calculation took a new
name and the metric kept v1's — `SUM(order_total)` is the calculation `order_total_amount`,
exposed as the metric `order_total`.

One thing genuinely changed shape. v1's `offset_window: 1 month` was grain-independent, while a
v2 window must be grouped by the key it orders on. So there is both a `cumulative_revenue`
(by day) and a `cumulative_revenue_by_month`, and `revenue_growth_mom` requires
`GROUP BY ordered_on.month`.

## How the project is laid out

```
models/
├── staging/          stg_* — the only models that touch raw data
├── marts/            datasets: the semantic layer, reading the models above
├── utilities/        calendar — the date spine
├── entities/         customer
├── constellations/   sales
├── rollups/          aggregate tables written in MetricFlow SQL
└── pages/            glossary.md — jaffle shop context, published with the layer
```

Datasets live in `models/marts/`. It is the layer marts always were, business concepts built on
staging, but as datasets the engine joins and aggregates at query time rather than tables built
ahead of time. So the folder keeps the familiar name, and holds no models.

Each is a `semantics.datasets` entry with `source: ref('stg_...')`, rather than inline on the
model. That is deliberate: a dataset is named for the business concept, and an inline dataset
takes the model's name — you would get `stg_orders`, not `orders`.

Objects can be split across files and merged, so another team can add sources to `customer` or
metrics to `sales` without touching these files.

Two folders are worth calling out:

- **`utilities/calendar`** is an ordinary model. v2 has no `time_spine` config — a spine is just a
  dataset with a complete set of values for a domain, which other datasets hold a relationship to.
- **`rollups/`** holds the only models *downstream* of the semantic layer. Everything else feeds
  into it; these read from it.

## MFv1 vs MFv2, measured

The same project, the same metrics, the same numbers — expressed in each spec. Counted from
the `v1-converted` branch, which holds the same project in the v1 spec. Comments excluded.

| | MFv1 | MFv2 | |
| --- | ---: | ---: | --- |
| business dbt models | 12 | **6** | the mart models are gone, and marts are datasets now; only staging remains |
| lines of model SQL | 246 | **104** | −58%, all of it pre-joining and pre-aggregation |
| metrics defined | 23 | **14** | filters, ratios and grains are query-time SQL now |
| semantic objects | 6 semantic models | 7 datasets, 1 entity, 1 constellation | |
| YAML in `models/`, structure | 501 | **439** | −12% |
| YAML in `models/`, labels + descriptions | 97 | 212 | a choice this repo makes, not a requirement |
| materialised queries | 3 `saved_queries` | 3 `metricflow=true` models | |

**The honest headline is models and metrics, not raw line count.** Total YAML in `models/`
grows, 598 → 651, because v2 asks you to declare every queryable column and because this
project documents nearly every field with a label and a description. Strip those and the
structural YAML shrinks by 12%. (It would be larger still without inheritance: a metric that
is exactly `AGG(dataset.calculation)` takes its label and description from that calculation,
so the wording is written once rather than at both levels.) Logic moves out of SQL and into declarations; it does not
evaporate, and anyone promising that v2 means "less code" is overselling it.

What actually disappears is the *duplication*:

- Six mart models whose only job was to pre-join and pre-aggregate things the engine can now do
  at query time. The marts layer stays, as datasets in `models/marts/`.
- Nine metric definitions that were a tenth metric plus a transformation. `food_revenue` is
  `revenue` with a filter; `lifetime_spend` is `order_total` grouped by customer;
  `average_order_value` is a ratio. v1 needed `type: simple`, `type: ratio` and
  `type: derived` for those; v2 needs MetricFlow SQL at the point of use, which you can see in
  `models/rollups/`.

Even the customer attributes the marts pre-computed, `customer_type` and `first_ordered_at`,
need no model: they are window calculations on `orders`. See
[Customer attributes are windows on orders](#customer-attributes-are-windows-on-orders).

Which is the whole of the reduction, and the line it comes down to:

> **v2 removes the need to pre-compute. It does not remove the need to prepare.**

In this project that is now literally true: no model pre-computes anything. Every model left is
staging, the date spine, or a rollup downstream of the semantic layer. The six staging models do
preparation — renaming, casting, unit conversion.

## Queries worth trying

MetricFlow v2 is queried in SQL. Start simple:

```sql
SELECT location.location_name, AGG(orders), AGG(revenue)
FROM sales
GROUP BY ALL
```

Then the things v1 made hard:

```sql
-- One query, two fact tables. Revenue lives in order_items, cost lives in
-- orders; the constellation joins them on whatever you group by.
SELECT ordered_on.month, AGG(revenue), AGG(order_cost), AGG(order_gross_profit)
FROM sales GROUP BY ALL

-- A one-to-many relationship, counted once per line item rather than once
-- per order. The compiler adds fan-out protection.
SELECT AGG(items.revenue) FROM orders

-- Window functions over an aggregate. `PARTITION BY EXCLUDING` means
-- "partition by every other key the query groups by", so one definition
-- serves any breakdown.
SELECT ordered_on.month, AGG(revenue_growth_mom), AGG(cumulative_revenue_by_month)
FROM order_items GROUP BY ALL

-- Two-level aggregation: sum revenue per customer, then average it.
SELECT AGG(avg_revenue_per_customer) FROM order_items

-- Customer attributes computed from their orders, with no mart: windows on
-- orders, read through the customer entity.
SELECT customer.type, YEAR(customer.first_ordered_at) AS cohort,
       AGG(customers), AGG(revenue)
FROM sales GROUP BY ALL

-- Fill the gaps against the date spine, so days without orders still appear.
SELECT ordered_on.day, COALESCE(AGG(revenue), 0)
FROM order_items GROUP BY ALL
ORDER BY ordered_on.day WITH FILL
```

## Modeling choices and limits

Some of what's here is the spec; some is judgement. The alternatives were reasonable too, so the
reasoning sits in comments next to each decision.

The limits this project runs into, each covered below:

- **A constellation can't hold a window at query grain**, so window metrics live on datasets. See
  [Window metrics live on datasets](#window-metrics-live-on-datasets-not-the-constellation).
- **`FILTER` over a constellation can only use roles**, so `large_orders` stays a defined metric.
  Same section.
- **An entity source must match one row per key, and nothing checks it.** A source with many
  rows per key multiplies metrics without an error. See
  [Customer attributes are windows on orders](#customer-attributes-are-windows-on-orders).

### `customer` is an entity; `location` is not

A relationship can target an entity or a dataset, and `orders` does one of each so you can compare
them side by side. You do **not** need an entity to express what v1 did with
`entity: {type: primary/foreign}` — a dataset relationship compiles to the same join and yields the
same dimensions. An entity earns its keep when the concept outgrows one table, when you want
attribute names that outlive the schema (`customer.name`, not `customer.customer_name`), or when
several facts must agree on it. Here it does all three: `customer` is sourced from *two* datasets,
`customers` for the name and `orders` for the derived attributes, and a query joins only the
sources it reads. [`models/entities/customer.yml`](models/entities/customer.yml) has the full
argument.

### Self-relationships are the role system, not the entity

`locations.location` looks redundant. It exists because a constellation role typed `REF(...)`
must be provided by a relationship, and a fact that *is* the referenced thing still has to point
at it. Not caused by the entity — `locations` has no entity in sight.

`customers.customer` is the same shape but is now **dead**: it was needed when `customers` was a
fact of the constellation, and since it stopped being one nothing reads it. Removing it changes
no result. Nothing tells you that — which is the same blind spot as a role assignment that stops
resolving, and worth knowing if you move facts around.

### Columns are declared only where a query names them

Calculations can read columns that `columns:` never declares, so `subtotal_cents` and friends feed
the dollar calculations while staying out of the query surface. `columns:` is an exposure list more
than a documentation list.

### Window metrics live on datasets, not the constellation

A constellation can't hold a window at query grain, so cumulative revenue and M/M growth are
calculations on `order_items`. Related: `FILTER` over a constellation can only use roles, which is
why `food_revenue` can be filtered at query time (`product` is a role) but `large_orders` can't
(`order_total` is a plain column) and stays a defined metric.

### Customer attributes are windows on orders

The customers mart materialised a few aggregates over a customer's orders that you **group by**,
not aggregate:

- `customer_type`: `'returning'` if the customer has more than one order
- `first_ordered_at` / `last_ordered_at`

`AGG(...)` can't produce these: grouping by `AGG(...) > 1` gives one value for the whole query,
not one per customer. A row-level window can. Each is a calculation on `orders`, partitioned by
customer:

```yaml
- name: customer_lifetime_orders
  expr: COUNT(*) OVER (PARTITION BY customer_id)
- name: customer_type
  expr: CASE WHEN customer_lifetime_orders > 1 THEN 'returning' ELSE 'new' END
```

The window runs over the whole dataset before a query's `WHERE`, so a customer's type stays a
lifetime fact under any filter. The `customer` entity reads these from `orders`, limited to each
customer's first order, because an entity source must match one row per key:

```yaml
- dataset: orders
  on: customer_id = :id AND customer_order_number = 1
```

Leave out the `customer_order_number = 1` condition and every order matches. Nothing errors, but
metrics grouped by `customer.type` are multiplied many times over.

The `customers` metric is counted the same way: on `orders`, at each customer's first order, so it
slices by first-order date and by the shop of that order.

The windows are
recomputed on every query. On a large orders table, a pre-computed model may still be worth it
for speed, but it is no longer needed to express them.

### How far you could go, and why we didn't

A dataset's source can be a dbt `source()` rather than a `ref()`, calculations render project macros
like `cents_to_dollars`, and a calculation can serve as the dataset key. Put together, the `stg_*`
layer is dissolvable: datasets could read the raw tables directly and this project could show *zero*
business models. That was tested, and returns identical numbers.

It isn't what the project does, because the mart models and the staging models are redundant for
different reasons. The mart models pre-computed, and v2 computes at query time. Staging *prepares* — renaming,
casting, unit conversion — and moving that into the semantic layer gives up unit tests, build-time
schema failure, consumers that aren't MetricFlow, and materialization. Hence the rule the project
follows:

> **v2 removes the need to pre-compute. It does not remove the need to prepare.**

## The glossary

The jaffle shop's own business context is published *with* the semantic layer as a page —
[`glossary`](models/pages/glossary.md), covering what each metric means and where two of them
disagree. Pages are for the people and agents querying the data, so the glossary is the only one;
everything about the spec itself lives in this README.

## Join the private preview

MetricFlow v2 on the dbt platform is in private preview. Preview participants get onboarding
onto the platform and the full v2 docs. To join, email
[zachary.mandell@dbtlabs.com](mailto:zachary.mandell@dbtlabs.com).
