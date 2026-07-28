# Frederic icon geometry

The Frederic icon uses an original lowercase `f` construction. The golden-ratio
system below is Frederic-specific geometry, not a claim about platform design
rules. `branding/generate-icons.mjs --check` recomputes every serialized anchor.

## Constants and platform boundary

- Canvas: `1024 × 1024`; brand blue: `#237BFF`.
- `φ = (1 + √5) / 2 = 1.618033989`.
- The white platform tile is the unchanged continuous `M512 100 … 924 … 100Z`
  path, with nominal bounds `100…924`. It is not a φ-shaped tile.
- Tile interior width: `T = 824`; module `u = T / φ⁴ = 120.219980`, serialized
  as `120.220`.

## Base grid and centering correction

The base grid uses `x₀ = 512 − u/φ = 437.699966`. Before correction, the
stroked mark bounds are `L = x₀ − 3u/2` and `R = x₀ + φu + u/2`; their center
is `x₀ + u/(2φ)`. The exact geometric correction is therefore
`δx = u/(2φ) = 37.150017`.

`δx` is applied uniformly to every mark x coordinate. The rendered stem center
is `x = x₀ + δx = 474.849983`. This gives outer bounds `294.519993…729.480007`
after the round-cap radius `u/2`, hence equal tile margins of
`194.519993` units on both sides.

## Canonical anchors and handles

`y₁ = 512 + u/φ³ = 540.380087`. The lower endpoint is deliberately shortened
to `y₂ = y₁ + 2u = 780.820047`; its outer round-cap bottom is `840.930037`,
leaving `83.069963` units to the tile bottom. The identity
`2 = φ² − 1/φ` keeps this endpoint within the same construction system.

| Item | Formula | Exact value | Serialized |
| --- | --- | ---: | ---: |
| Stem and curve start x | `x₀ + δx` | 474.849983 | 474.850 |
| Crossbar left x | `x₀ − u + δx` | 354.629987 | 354.630 |
| Crossbar/right hook x | `x₀ + φu + δx` | 669.369997 | 669.370 |
| Curve first handle x | stem x | 474.849983 | 474.850 |
| Curve second handle x | `x₀ + φu − u/φ + δx` | 595.069963 | 595.070 |
| Crossbar y | `y₁` | 540.380087 | 540.380 |
| Curve start y | `y₁ − u/φ` | 466.080054 | 466.080 |
| First handle y | curve start minus `u` | 345.860074 | 345.860 |
| Second handle y | `y₁ − φ²u` | 225.640094 | 225.640 |
| Hook terminal y | second handle plus `u/φ` | 299.940128 | 299.940 |
| Bottom terminal y | `y₂` | 780.820047 | 780.820 |

The continuous stem/hook is:

```svg
M474.850 780.820V466.080C474.850 345.860 595.070 225.640 669.370 299.940
```

The round-capped crossbar is `M354.630 540.380H669.370`. Both strokes have
width `120.220`, blue `#237BFF`, and no fill, gradient, shadow, transform, or
effect. At their shared right endpoint, the clearance between the round hook
cap and the crossbar stroke is `u = 120.220` vector units. Separately, the
raster probes sample the interior curve at `x = stem x + u/φ` and enforce the
observed pixel aperture rather than assuming the endpoint clearance.

The shortened lower stem is an optical-balance correction: the heavier curved
hook sits above the crossbar, so the lower terminal is raised to restore calm
tile whitespace without introducing a freehand coordinate.
