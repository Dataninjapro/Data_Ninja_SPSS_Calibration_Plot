# SPSS Calibration (v1.0) — Brier, ICI, Logistic Recalibration & Calibration Plot

A compact SPSS syntax workflow to evaluate **probability calibration** for a binary classifier:
- **Brier score**
- **Bin-based calibration table** (mean predicted vs. observed)
- **ICI** (bin-based and “smooth” via logistic recalibration)
- **Calibration plot** (bins + 45° reference + Loess curve)

> Encoding: **UTF-8**

---

## What’s included

This repository contains a single SPSS syntax script (v1.0) organized into modules:

- **Module 0** — Setup & assumptions  
- **Module 2** — Per-case terms (Brier term, clipped probability, logit)
- **Module 3** — Overall Brier score (summary)
- **Module 4** — Calibration bins (NTILES) + aggregated bin dataset for plotting
- **Module 5** — Bin-based ICI
- **Module 6** — Logistic recalibration + “smooth” ICI
- **Module 7** — Calibration plot (bins + 45° + Loess)

> Note: Module numbering intentionally follows the project evolution (Module 1 is not part of this v1.0 script).

---

## Requirements

- IBM SPSS Statistics (any modern version that supports `GGRAPH` + GPL; typically v24+ is safe).
- A dataset file named **`Calibration.sav`** (or update the `GET FILE=...` path in Module 0).

---

## Expected input variables

Your `Calibration.sav` must include at minimum:

- `Y` — binary outcome (0/1)
- `P_HAT` — predicted probability (should be **0–1**)

### Important note about `P_HAT` range
In the current Module 0 comments it says: “P_HAT is probability between 0 to 10”.  
**That is a typo.** The workflow assumes `P_HAT` is a probability in **[0, 1]**.

If your predictions are on another scale, convert them to [0, 1] before running the script.

---

## How to run

1. Open SPSS Statistics.
2. Open the `.sps` syntax file from this repository.
3. In **Module 0**, update the working directory:
```spss
  CD "C:\temp\Calibration". 
```

Ensure the input file path is correct:
```spss
  GET FILE='Calibration.sav'.
```

Run the script top-to-bottom.

Outputs (what you get):

## Variables created in CALIB_MAIN
- **BRIER_TERM** — per-case (P_HAT - Y)^2
- **P_CLIP** — clipped probability to avoid infinite logits
- **LOGIT_PHAT** — logit(P_CLIP)
- **P_BIN** — bin index (NTILES)
- **P_MEAN, Y_OBS, P_MIN, P_MAX, N_BIN** — bin summaries (added back to each case via AGGREGATE)
- **P_CAL_BIN** — calibrated probability per case based on bin observed rate (Y_OBS)
- **ICI_BIN_TERM, ICI_BIN** — bin-based ICI term and mean ICI
- **P_CAL_LOGIT** — recalibrated probability from logistic model
- **ICI_LOGIT_TERM, ICI_LOGIT** — “smooth” ICI term and mean ICI

* A plotting dataset CALIB_BINS

Module 4 creates a dataset copy CALIB_BINS and keeps one row per bin (for cleaner plotting).

* Printed summary tables

Brier (mean of BRIER_TERM)
ICI (mean of ICI_BIN_TERM and ICI_LOGIT_TERM)

* Calibration plot

Module 7 renders:
Red points: (mean predicted in bin, observed event rate in bin)
Grey Loess smoothing line
45° reference line

* Configuration knobs
Number of bins (NTILES)
Set in Module 4:
```spss
RANK VARIABLES=P_HAT
  /NTILES(10) INTO P_BIN.
```

Change 10 to your desired number of bins.

* Loess smoothing
In Module 7:
```spss
smooth.loess(P_MEAN*Y_OBS, proportion(0.5))
```
Adjust proportion(0.5) if you want a smoother/more flexible curve.


## **Known issues & lessons learned (from development)**

1. Chart template interference (important)

SPSS chart templates (e.g., a global template such as “bright”) can silently override GPL styling
(colors, point sizes, etc.) and cause the plot to look “stuck” on defaults.
Workaround implemented in Module 7:

```spss
SET CTEMPLATE NONE.
```

If plot styling still looks wrong, also verify in SPSS UI:
Edit → Options → Charts → Chart Template is not forcing a template.

2. Point styling not responding

We observed cases where ELEMENT: point(... size(...) color(...)) did not apply as expected.
Root cause was the chart template override (see item #1). Disabling the template resolved it.

3. Calibration curve “looks inverted”

In earlier exploration (especially with non-logistic ML models like MARS), we encountered cases
where predicted probabilities appeared reversed (high predicted corresponding to low observed).
This is not expected for well-behaved probability outputs and may indicate:
the event coding is flipped (Y=1 vs Y=0 meaning reversed),
the model outputs are 1 - p instead of p,
or a scoring/export mismatch.
For this v1.0 logistic calibration workflow, ensure:
Y=1 corresponds to the event of interest,
P_HAT is the probability of Y=1.
Extreme probabilities and infinite logits
Exact 0 or 1 probabilities cause LN(p/(1-p)) to explode.
Implemented fix in Module 2 using clipping:
```spss
COMPUTE P_CLIP = MAX(MIN(P_HAT, 0.999999), 0.000001).
```
*** License ****

All rights reserved.
Copyright (c) 2025, Data Ninja / Meni Berger.
No part of this repository may be used, copied, modified, or distributed without explicit permission.

Contact

For questions or collaboration:
Meni Berger — Data Scientist (DataNinjaPro@gmail.com)
