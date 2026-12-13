# Formulas and diagrams

A release note from a project that writes prose around mathematics.

The Lagrangian in the notebook is

$$
\mathcal{L} = \frac{1}{2} m \dot{q}^2 - V(q)
$$

and a fenced formula says the same thing:

```math
\int_0^1 x^n \, dx = \frac{1}{n+1}
```

## A diagram

The flow the file describes is a diagram no native renderer draws yet, so the preview shows the
etching itself, labelled, instead of a blank space:

```mermaid
flowchart LR
  File -->|bytes| Parser
  Parser -->|blocks| Renderer
  Renderer -->|text| View
```

## Notes

> A quote that carries a formula:
>
> $$
> a^2 + b^2 = c^2
> $$

| Symbol | Meaning | Value |
|:-------|:-------:|------:|
| `m` | mass | 1.0 |
| `q` | position | 0.5 |
| `ħ` | reduced Planck | 1.055 |

LaTeX the typesetter does not know is shown as its source rather than as nothing:

$$
\unknowncommand{x}
$$
