# Does retirement change mental health?

*Course project, Jönköping University · Predictive Analysis · 2026*

A comparison of three methods on European survey data for people aged 50 and over. The outcome is EURO-D, a scale of depressive symptoms from 0 to 12.

![Symptoms by age, and the estimated effect of retirement under each method](figures/retirement.png)

## Findings

- **A strong result came from one modelling choice.** Reaching 65 is used as an instrument for retirement. If the model controls only for age at the first interview, retirement appears to cut symptoms by 0.43 points.
- **Controlling for current age removes it.** The estimate becomes 0.06 (standard error 0.06), which is indistinguishable from zero.
- **Following the same people over time gives a small reduction** of 0.10 points on the 12-point scale. That may partly reflect who chooses to retire and when.

| Model | Effect | Std. error |
|---|---|---|
| OLS, age at first interview | -0.237 | 0.011 |
| IV, age at first interview | -0.430 | 0.021 |
| OLS, current age, country, wave | -0.049 | 0.013 |
| IV, current age, country, wave | 0.056 | 0.060 |
| Fixed effects, wave | -0.096 | 0.015 |

## Limits

Pension ages differ by country, gender and year, so a single cut-off at 65 is a rough instrument.

## What changed since the coursework

The submitted paper concluded that retirement improves mental health. Its data still contained SHARE's negative codes for missing answers, which were treated as real scores. It also controlled only for age at the first interview. Fixing both changed the conclusion.

## Run it

The data cannot be shared here. Researchers can apply for easySHARE release 9.0.0 through the [SHARE project](https://share-eric.eu/).

```
pip install -r requirements.txt
python python/retirement_depression.py path/to/easySHARE_rel9-0-0.dta
```

The original Stata analysis, with the two corrections marked, is in `stata/retirement_depression.do`.

**Author:** Shayan Gharayaghzandi
