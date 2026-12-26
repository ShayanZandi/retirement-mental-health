"""Does retirement change depressive symptoms? OLS, IV and fixed effects.

Needs easySHARE release 9.0.0 (see README). Run from the repository root:
    python python/retirement_depression.py path/to/easySHARE_rel9-0-0.dta
"""
import sys
from pathlib import Path

import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
import statsmodels.api as sm
from linearmodels.iv import IV2SLS

ROOT = Path(__file__).resolve().parents[1]
GREEN, RUST, GREY = "#14362c", "#bb4726", "#8a978f"
COLS = ["mergeid", "wave", "country", "age", "female", "eduyears_mod", "ep005_", "eurod",
        "partnerinhh", "thinc_m", "chronic_mod", "adlwa", "sphus"]
CONTROLS = ["const", "female", "edu", "partner", "log_income", "chronic_mod", "adlwa", "sphus"]


def load(path):
    df = pd.read_stata(path, columns=COLS, convert_categoricals=False).sort_values(["mergeid", "wave"])
    # SHARE stores missing answers as negative codes. They must not enter as values.
    for c in ["eurod", "eduyears_mod", "chronic_mod", "adlwa", "sphus"]:
        df.loc[df[c] < 0, c] = np.nan
    df.loc[df.thinc_m <= 0, "thinc_m"] = np.nan
    df["edu"] = df.groupby("mergeid").eduyears_mod.transform("first")
    df = df[(df.age >= 50) & df.ep005_.isin([1, 2, 3])].copy()  # retired, working, unemployed
    g = df.groupby("mergeid")
    df["age_first"] = g.age.transform("first")
    df["log_income"] = np.log(g.thinc_m.transform("first"))
    df["retired"] = (df.ep005_ == 1).astype(float)
    df["eligible"] = (df.age >= 65).astype(float)
    df["partner"] = (df.partnerinhh == 1).astype(float)
    df["const"], df["age_c"] = 1.0, df.age - 65
    df["age_c2"] = df.age_c ** 2
    df["pid"] = df.mergeid.astype("category").cat.codes
    return df


def add_dummies(df):
    d = pd.concat([pd.get_dummies(df.wave, prefix="w", drop_first=True),
                   pd.get_dummies(df.country, prefix="c", drop_first=True)], axis=1).astype(float)
    return df.join(d), list(d)


def ols_iv(df, x):
    s = df[["eurod", "retired", "eligible", "pid"] + x].dropna()
    o = sm.OLS(s.eurod, s[["retired"] + x]).fit(cov_type="cluster", cov_kwds={"groups": s.pid})
    i = IV2SLS(s.eurod, s[x], s.retired, s.eligible).fit(cov_type="clustered", clusters=s.pid)
    return (o.params["retired"], o.bse["retired"]), (i.params["retired"], i.std_errors["retired"]), len(s)


def fixed_effects(df):
    x = ["retired", "chronic_mod", "adlwa", "sphus", "age_c2"] + [c for c in df if str(c).startswith("w_")]
    s = df[["eurod", "pid"] + x].dropna()
    z = s.drop(columns="pid") - s.groupby("pid")[["eurod"] + x].transform("mean")
    m = sm.OLS(z.eurod, z[x]).fit(cov_type="cluster", cov_kwds={"groups": s.pid})
    return (m.params["retired"], m.bse["retired"]), len(s)


def main(path):
    df, dummies = add_dummies(load(path))
    rows = []

    def add(label, est, n):
        rows.append(dict(model=label, estimate=est[0], std_error=est[1], observations=n))

    o, i, n = ols_iv(df, CONTROLS + ["age_first"])
    add("OLS, age at first interview", o, n); add("IV, age at first interview", i, n)
    o, i, n = ols_iv(df, CONTROLS + ["age_c", "age_c2"] + dummies)
    add("OLS, current age, country, wave", o, n); add("IV, current age, country, wave", i, n)
    e, n = fixed_effects(df)
    add("Fixed effects, wave", e, n)
    res = pd.DataFrame(rows)
    (ROOT / "results").mkdir(exist_ok=True)
    res.round(3).to_csv(ROOT / "results" / "estimates.csv", index=False)
    print(res.round(3).to_string(index=False))

    v = df.dropna(subset=["eurod"])
    v = v[v.age.between(52, 82)].assign(year=lambda d: np.floor(d.age))
    by_age = v.groupby("year").agg(depression=("eurod", "mean"), retired=("retired", "mean"), n=("eurod", "size"))
    by_age.round(3).to_csv(ROOT / "results" / "means_by_age.csv")
    print(by_age.n.min())
    fig, axes = plt.subplots(1, 2, figsize=(12.5, 5.2))
    ax = axes[0]
    ax.plot(by_age.index, by_age.depression, color=GREEN, lw=2.4)
    ax.axvline(65, color=GREY, ls="--", lw=1)
    ax.set(xlabel="Age", ylabel="Mean EURO-D score (higher = more symptoms)", ylim=(1.8, 3.2))
    ax.annotate("Age 65", (65, 3.12), xytext=(5, 0), textcoords="offset points", color="#55625b")
    ax.set_title("Symptoms by age show no jump at 65", loc="left")
    ax = axes[1]
    r = res.iloc[::-1].reset_index(drop=True)
    for k, row in r.iterrows():
        c = RUST if "first interview" in row.model else GREEN
        ax.hlines(k, row.estimate - 1.96 * row.std_error, row.estimate + 1.96 * row.std_error, color=c, lw=2.4)
        ax.plot(row.estimate, k, "o", color=c, ms=8)
    ax.axvline(0, color=GREY, lw=1); ax.set_yticks(r.index, r.model)
    ax.set_xlabel("Estimated effect of retirement on EURO-D (0–12 scale)")
    ax.set_title("The IV effect disappears with current age", loc="left")
    for ax in axes:
        ax.spines[["top", "right"]].set_visible(False)
    fig.tight_layout(); (ROOT / "figures").mkdir(exist_ok=True)
    fig.savefig(ROOT / "figures" / "retirement.png", dpi=200)


if __name__ == "__main__":
    main(sys.argv[1])
