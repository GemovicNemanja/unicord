# Units

Unicord knows unit algebra, not unit lists. Every dimension, unit, prefix and currency it knows is data in [units.json](units.json), whose shape is [units.schema.json](units.schema.json); a file adds its own units, and values keep the unit they were written in.

## The registry

- **Dimensions.** The SI base dimensions (`mass`, `length`, `time`, `temperature`, `amount` of substance, electric `current`, `luminous` intensity), `information`, `angle`, `dimensionless`, `count`, `level`, and `currency`. A unit's dimension is a product of base dimensions with integer powers.
- **Factors** are exact rationals to the dimension's base, pinned to the format version, so a conversion gives the same digits on every device. An affine unit alone also has an `offset`: base = value × factor + offset.
- **IDs are case-sensitive.** An alias reads as its unit with `unit_alias`, whose safe fix writes the ID. Prefixed and derived forms are not listed: `prefixes` apply to every unit marked `prefixes`, and a listed ID or alias wins over a prefixed reading (`dB` is the decibel, `cd` the candela). `µ` is an alias of the prefix `u`.
- **Named counts.** Each count unit a file defines is a dimension of its own, named after the unit, so values in two of them are never added (`count_units_mixed`). `dimension: count` accepts plain counts and every named count. A plain number joins a named count only as a literal with its unit (`15 cig`) or through `quantity()`.
- **Affine dimensions.** Temperatures add only as differences (`temperature_affine`) and their fields default to `mean`. Inside a compound unit, a product, a quotient or a power other than 1, an affine unit stands for a difference and converts by its factor alone: `100 degC/h` is `180 degF/h`.
- **`level`** holds `dB`, which never converts.

## Unit expressions

```ebnf
unit = term , { ( "*" | "·" | "/" ) , term } ;     (* evaluated left to right *)
term = [ number ] , id , [ "^" , [ "-" ] , digit , { digit } ] ;
```

- `kg/m^2`, `mg/dL`, `L/100km` and `EUR/kWh` are units without registry entries; a number in a term scales it. An ID followed directly by digits, `m2`, reads as that power with `unit_alias`.
- **Converting** needs one dimension; across dimensions it needs a declared conversion. A value whose unit does not convert to its field's is `unit_dimension_mismatch`.
- **In a definition**, an ID no scope defines makes a new count of that file, with `unit_new`; one within edit distance 1 of a known ID is `unit_unknown` with that ID as its suggestion. **In an entry**, an unknown ID is `unit_unknown`: entries never create units, so a typo never becomes data.

## Scopes

A unit is looked up from the most specific scope: an item's `units` (on a collection with `item_units: true`, for quantity fields beside a link to the item; `units_from` names the link when there are several), then the file's `units`, then `registry.md`'s, then [units.json](units.json). A definition is a scaled unit (`glass: "250 mL"`) or a new dimension (`lap: {dimension: count}`, with an optional `label`, `aliases`, `variable: true` and, for a variable one, `minor_unit`). A file that defines a registry unit again uses its own, with `unit_redefined`. A file's units are in scope for its own fields and entries only: a tracker that links a collection does not see the collection's units, so a unit both use is defined in `registry.md`, and a named count two files define separately is two dimensions.

## Conversions

Some conversions hold for one thing only: a density, a molar mass, an energy content. They are declared where they are true, as `convert: {"1 mL": "1.03 g"}`, on an item, a field, a tracker or collection, or `registry.md`, most specific first. A conversion across dimensions is used only when one is declared on the value's path, else `convert_missing`.

## Currencies and rates

- Currencies share the `currency` dimension and have no fixed factors. `currencies` lists every ISO 4217 code with its minor unit.
- **A rate** is written after the amount, `18.50 CHF @1.0710`: the price of one unit of the amount's currency in the field's unit, as the source stated it. It is stored with the entry and never fetched. The converted amount is held at the field currency's minor unit, half away from zero, once per entry.
- An amount in another currency without a rate is `rate_missing`: it counts in its own currency and is left out of sums in the field's unit. A rate on a unit with a fixed factor is `rate_redundant` and ignored. A file's dimension declared `variable: true` works like `currency`.

## Display

Values are stored as entered; display chooses a unit and a form and never changes a value.

- **The unit** shown is the field's `display.unit`, else the tracker's `view.display_unit`, else the setting of the value's dimension (`units.mass`, `units.volume`, `units.length`, `units.energy`). A setting naming a unit shows every value of its dimension in that unit. At `auto`, a value is shown in the unit the `display.systems` table of the setting `units.system` maps its unit to, and energy in the unit the `display.regions` table of the Mac's region maps it to; a unit the table does not map is shown as written.
- **Forms:** `decimal`, `h:mm`, `m:ss`, `h:mm:ss` and `percent`. `display.per` shows a quotient per a reference amount (`{per: "100 m", format: "m:ss"}`), and a speed may be shown as time per length and back.
- **Rounding** is to the field's or formula's `precision`, else the value's own decimals, half away from zero.
- `display.split` is reserved.
