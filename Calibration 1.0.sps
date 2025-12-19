* Encoding: UTF-8.
* ============================================
* Calibration Module 0 - Setup & Assumptions.
* ============================================.

CD "C:\temp\Calibration".

* 1. Load file.
GET FILE='Calibration.sav'.

* 2. Name the dataset.
DATASET NAME CALIB_MAIN.

* 3. Assumptions:
*    -  Y is 0/1.
*    -  P_HAT is probability between 0 to 10.
*    - The current dataset contains validation / test data:the model was trained on a separate training sample,
*      and P_HAT was computed out-of-sample (no re-use of the training data).
*    -The number of bins for calibration (e.g., NTILES) will be set manually in Module 4.


* ============================================
* Calibration Module 2 - Per-case terms.
* ============================================.

* 1. Brier term = (p - y)**2 for each case.
COMPUTE BRIER_TERM = (P_HAT - Y)**2.

* 2. Clip P_HAT to avoid infinite logits.
COMPUTE P_CLIP = MAX(MIN(P_HAT, 0.999999), 0.000001).

* 3. Compute logit(P_HAT) for the calibration model.
COMPUTE LOGIT_PHAT = LN(P_CLIP / (1 - P_CLIP)).

EXECUTE.

* ============================================
* Calibration Module 3 - Overall Brier score.
* ============================================.

DESCRIPTIVES VARIABLES=BRIER_TERM
  /STATISTICS=MEAN STDDEV MIN MAX.

* ============================================
* Calibration Module 4 - Calibration bins.
* ============================================.


* 1. Split P_HAT into NTILES (e.g., 10 deciles).
RANK VARIABLES=P_HAT
  /NTILES(10) INTO P_BIN.
EXECUTE.

* 2. Aggregate by P_BIN ? mean predicted, mean observed, range and bin size.
AGGREGATE
  /OUTFILE=* MODE=ADDVARIABLES
  /BREAK = P_BIN
  /P_MEAN = MEAN(P_HAT)
  /Y_OBS  = MEAN(Y)
  /P_MIN  = MIN(P_HAT)
  /P_MAX  = MAX(P_HAT)
  /N_BIN  = N.
EXECUTE.

* 3. Create a copy of the dataset for plotting (one row per bin).
DATASET COPY CALIB_BINS.
DATASET ACTIVATE CALIB_BINS.

SORT CASES BY P_BIN.
MATCH FILES 
    /FILE=* 
    /BY=P_BIN 
    /FIRST=FIRST_IN_BIN.
SELECT IF FIRST_IN_BIN.
EXECUTE.

* ============================================
* Calibration Module 5 - Bin-based ICI.
* ============================================.

DATASET ACTIVATE CALIB_MAIN.

* 1. P_CAL_BIN ? "calibrated" probability by bin (Y_OBS).
*    Y_OBS is already computed for each record in Module 4.
COMPUTE P_CAL_BIN = Y_OBS.

* 2. Compute |P_CAL_BIN - P_HAT| for each case.
COMPUTE ICI_BIN_TERM = ABS(P_CAL_BIN - P_HAT).
EXECUTE.

* 3. Mean = bin-based ICI (ICI_BIN).
DESCRIPTIVES VARIABLES=ICI_BIN_TERM
  /STATISTICS=MEAN STDDEV MIN MAX.

* Optional ? store as a constant variable:
AGGREGATE
  /OUTFILE=* MODE=ADDVARIABLES
  /ICI_BIN = MEAN(ICI_BIN_TERM).
*EXECUTE.

* ============================================
* Calibration Module 6 – Logistic calibration & smooth ICI.
* ============================================.

DATASET ACTIVATE CALIB_MAIN.

* 1. Logistic regression of Y on LOGIT_PHAT.
LOGISTIC REGRESSION VARIABLES Y
  /METHOD=ENTER LOGIT_PHAT
  /SAVE=PRED(P_CAL_LOGIT).

* In the coefficients table:
*  - Constant = Calibration-in-the-large (intercept).
*  - LOGIT_PHAT = Calibration slope.

* 2. “Smooth” ICI – based on calibrated probability from the model.
COMPUTE ICI_LOGIT_TERM = ABS(P_CAL_LOGIT - P_HAT).
EXECUTE.

DESCRIPTIVES VARIABLES=ICI_LOGIT_TERM
  /STATISTICS=MEAN STDDEV MIN MAX.

* Optional – store as a constant variable:
AGGREGATE
  /OUTFILE=* MODE=ADDVARIABLES
  /ICI_LOGIT = MEAN(ICI_LOGIT_TERM).
*EXECUTE.

* ============================================
* Calibration Module 7 – Calibration plot (bins + 45° + Loess).
* ============================================.

DATASET ACTIVATE CALIB_BINS.

* Disable any global chart template for calibration plots.
SET CTEMPLATE NONE.

* Ensure bins are ordered by mean predicted probability.
SORT CASES BY P_MEAN.
EXECUTE.

GGRAPH
  /GRAPHDATASET NAME="calibdata" VARIABLES=P_MEAN Y_OBS
  /GRAPHSPEC SOURCE=INLINE.
BEGIN GPL
  SOURCE: s = userSource(id("calibdata"))
  DATA: P_MEAN = col(source(s), name("P_MEAN"))
  DATA: Y_OBS  = col(source(s), name("Y_OBS"))
  DATA: x = iter(0, 1, 0.01)
  GUIDE: axis(dim(1), label("Predicted probability (mean in bin)"))
  GUIDE: axis(dim(2), label("Observed event rate"))
  SCALE: linear(dim(1), min(0), max(1))
  SCALE: linear(dim(2), min(0), max(1))
  ELEMENT: point(
    position(P_MEAN*Y_OBS),
    size(size."10px"),
    color.interior(color.red),
    color.exterior(color.red),
    shape(shape.circle))
  ELEMENT: line(position(smooth.loess(P_MEAN*Y_OBS, proportion(0.5))),
                size(size."0.5"),
                color(color.grey))
  ELEMENT: line(position(x*x), shape(shape.dash), size(size."1.0"))
END GPL.

