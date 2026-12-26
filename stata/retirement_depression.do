*******************************************************
* Retirement and depressive symptoms
* Author: Shayan Gharayaghzandi
* Run from the repository root:  do stata/retirement_depression.do
* Twist: Retirement -> Depression (EURO-D)
*******************************************************

clear all
set more off

* Load data (edit path)
use "data/easySHARE_rel9-0-0.dta", clear

egen pid = group(mergeid)
xtset pid wave

bys pid (wave): gen baseline = (_n==1)
tab baseline

gen edu_base = eduyears_mod if baseline==1
bys pid: egen edu_bl = max(edu_base)
replace edu_bl = . if edu_bl < 0
summ edu_bl
*******************************************************
* STEP 2.1: EURO-D quick check
*******************************************************
describe eurod euro1-euro12
tab wave if !missing(eurod)
summ eurod, detail
misstable summarize eurod

*******************************************************
* STEP 2.2: Final outcome variable
*******************************************************
capture drop dep
gen dep = eurod
replace dep = . if dep < 0   // SHARE codes missing answers as negative numbers
label variable dep "Depression (EURO-D, higher = worse)"
summ dep

*******************************************************
* STEP 2.3: Age restriction (50+)
*******************************************************
keep if age >= 50
summ age

*******************************************************
* STEP 2.4: Labor market attachment
* Keep: retired, employed/self-employed, unemployed, disabled
*******************************************************
keep if inlist(ep005_, 1, 2, 3, 4)
tab ep005_

*******************************************************
* STEP 2.5: Drop permanently sick/disabled (avoid bad identification)
*******************************************************
drop if ep005_ == 4
tab ep005_

*******************************************************
* STEP 2.6: Retirement dummy
*******************************************************
capture drop retired
gen retired = (ep005_ == 1)
label variable retired "Retired (=1)"
tab retired

*******************************************************
* STEP 2.7: Panel declaration (mergeid is string)
*******************************************************
capture drop pid
egen pid = group(mergeid)

xtset pid wave
xtdescribe

*******************************************************
* STEP 2.8: Work -> retired transition (needs xtset first)
*******************************************************
capture drop work work_to_ret
gen work = (ep005_ == 2)
label variable work "Working (=1)"

gen work_to_ret = (L.work==1 & work==0 & retired==1)
label variable work_to_ret "Transition work -> retired"

tab work_to_ret

*******************************************************
* Save working file (recommended)
*******************************************************
save "data/working_step2.dta", replace

*******************************************************
* STEP 2.10: Years since retirement (constructed)
*******************************************************
capture drop first_ret_wave ret_wave y_since_ret

bys pid (wave): gen first_ret_wave = wave if retired==1
bys pid: egen ret_wave = min(first_ret_wave)

gen y_since_ret = wave - ret_wave
replace y_since_ret = 0 if y_since_ret < 0 | missing(y_since_ret)

label variable y_since_ret "Years since retirement (waves)"

summ y_since_ret

*******************************************************
* STEP 2.11: Baseline indicator
*******************************************************
capture drop baseline
bys pid (wave): gen baseline = (_n==1)
tab baseline

*******************************************************
* STEP 2.12: Lagged baseline outcome
*******************************************************
capture drop dep_lag
gen dep_lag = L.dep
summ dep_lag

*******************************************************
* STEP 2.13: Baseline age
*******************************************************
capture drop age_base age_bl
gen age_base = age if baseline==1
bys pid: egen age_bl = max(age_base)
summ age_bl

*******************************************************
* STEP 2.14: Gender (time-invariant)
*******************************************************
summ female

*******************************************************
* STEP 2.15: Baseline education (cleaned)
*******************************************************
replace edu_bl = . if edu_bl < 0
summ edu_bl
	
	*******************************************************
* STEP 2.16: Living with partner (baseline)
*******************************************************
capture drop partner_bl
gen partner_bl = (partnerinhh == 1)
label variable partner_bl "Living with partner (=1)"
tab partner_bl
*******************************************************
* STEP 2.17: Baseline log household income (clean)
*******************************************************
* 1) Clean raw income
replace thinc_m = . if thinc_m <= 0

* 2) Baseline income
capture drop inc_base inc_bl
gen inc_base = thinc_m if baseline==1
bys pid: egen inc_bl = max(inc_base)

* 3) Log baseline income
capture drop linc_bl
gen linc_bl = ln(inc_bl)
replace linc_bl = . if linc_bl < 0

summ linc_bl

*******************************************************
* STEP 2.18: Baseline chronic conditions (clean)
*******************************************************
replace chronic_mod = . if chronic_mod < 0
summ chronic_mod

*******************************************************
* STEP 2.19: ADL limitations (clean)
*******************************************************
replace adlwa = . if adlwa < 0
summ adlwa

*******************************************************
* STEP 2.20: Self-perceived health (clean)
*******************************************************
replace sphus = . if sphus < 0
summ sphus

*******************************************************
* STEP 3.1: Descriptive stats – depression by retirement
*******************************************************
table retired, statistic(mean dep) statistic(sd dep)

*******************************************************
* STEP 3.2: Mean depression by retirement status
*******************************************************
graph bar (mean) dep, over(retired) ///
    ytitle("Mean EURO-D depression") ///
    blabel(bar, format(%4.2f))

	*******************************************************
* STEP 3.3: Depression by years since retirement
*******************************************************
table y_since_ret, statistic(mean dep)

preserve
collapse (mean) dep, by(y_since_ret)
twoway connected dep y_since_ret, sort ytitle("Mean EURO-D depression") xtitle("Years since retirement (waves)")
restore
*******************************************************
* STEP 4.1: Baseline pooled OLS regression
* Outcome: EURO-D depression
* Controls: baseline demographics, SES, and health
* Standard errors clustered at individual (pid) level
*******************************************************
xtset

reg dep retired age_bl female edu_bl partner_bl linc_bl chronic_mod adlwa sphus, vce(cluster pid)

*******************************************************
* STEP 4.2: Dynamic specification – lagged depression
* Purpose: control for state dependence / pre-trends
* Note: dep_lag is missing for first observation per person
*******************************************************
capture drop dep_lag
gen dep_lag = L.dep

summ dep_lag

reg dep dep_lag retired age_bl female edu_bl partner_bl linc_bl chronic_mod adlwa sphus, vce(cluster pid)

*******************************************************
* STEP 4.3: Fixed effects (within) regression
* Controls for all time-invariant individual traits
* (e.g., personality, early-life health, genetics)
* SEs clustered at individual (pid) level
*******************************************************

xtreg dep retired dep_lag age_bl female edu_bl partner_bl linc_bl chronic_mod adlwa sphus, fe vce(cluster pid)
*******************************************************
* STEP 4.4: Event-study style dynamics around retirement
* y_since_ret = 0 is the retirement wave
* Negative values = pre-retirement
*******************************************************
xtreg dep i.y_since_ret dep_lag adlwa sphus chronic_mod, fe vce(cluster pid)

*******************************************************
* STEP 5.1: Retirement eligibility instrument
* Instrument = age >= statutory retirement age
* Exploits policy-driven retirement incentives
*******************************************************
gen eligible = (age >= 65)
label variable eligible "Retirement eligible (age >= 65)"
tab eligible
*******************************************************
* STEP 5.2: First-stage regression
* Checks strength of eligibility as predictor of retirement
*******************************************************
reg retired eligible age_bl female edu_bl partner_bl linc_bl chronic_mod adlwa sphus, vce(cluster pid)
*******************************************************
* STEP 5.3: IV regression (2SLS)
* Retirement instrumented by eligibility
*******************************************************
ivregress 2sls dep (retired = eligible) age_bl female edu_bl partner_bl linc_bl chronic_mod adlwa sphus, vce(cluster pid)

estat firststage

* STEP 5.3b: Same model with current age, country and wave effects.
* The instrument is a function of current age, so age itself must be controlled for.
gen age_c = age - 65
ivregress 2sls dep (retired = eligible) c.age_c##c.age_c female edu_bl partner_bl linc_bl chronic_mod adlwa sphus i.country i.wave, vce(cluster pid)

* STEP 5.4: Compare OLS, FE, and IV estimates

est clear

eststo ols: reg dep retired age_bl female edu_bl partner_bl linc_bl chronic_mod adlwa sphus, vce(cluster pid)

eststo fe: xtreg dep retired dep_lag adlwa sphus chronic_mod, fe vce(cluster pid)

eststo iv: ivregress 2sls dep (retired = eligible) age_bl female edu_bl partner_bl linc_bl chronic_mod adlwa sphus, vce(cluster pid)

esttab ols fe iv, se star(* 0.10 ** 0.05 *** 0.01) keep(retired) label

************************************************************
* Robustness check 1:
* Exclusion restriction test below retirement age (60–64)
* Eligibility should NOT affect depression before eligibility
************************************************************

preserve
keep if age >= 60 & age < 65
reg dep eligible age_bl female edu_bl partner_bl linc_bl chronic_mod adlwa sphus, vce(cluster pid)
restore

************************************************************
* Robustness check 2:
* Placebo test around retirement cutoff (ages 60–70)
* Tests whether eligibility directly affects depression
************************************************************

preserve
keep if age >= 60 & age <= 70
reg dep eligible age female edu_bl partner_bl linc_bl chronic_mod adlwa sphus, vce(cluster pid)
restore

************************************************************
* Graphical RD-style check:
* Mean depression by age (60–70) with cutoff at age 65
* Visual inspection for discontinuity at eligibility threshold
************************************************************

preserve
keep if age >= 60 & age <= 70
collapse (mean) dep, by(age)
twoway line dep age, ///
    xline(65, lpattern(dash)) ///
    ytitle("Mean EURO-D depression") ///
    xtitle("Age")
restore

*******************************************************
* STEP 6: Predictive analysis (out-of-sample performance)
* Goal: Predict EURO-D depression using baseline covariates
*******************************************************

* STEP 6.1: Train–test split (70/30)
set seed 12345
capture drop u train
gen u = runiform()
gen train = (u <= 0.7)

tab train

*******************************************************
* STEP 6.2: Predictive OLS model (TRAIN sample)
*******************************************************

reg dep age female edu_bl partner_bl linc_bl chronic_mod adlwa sphus if train == 1

*******************************************************
* STEP 6.3: Out-of-sample prediction (TEST sample)
*******************************************************

capture drop dep_hat
predict dep_hat if train == 0

*******************************************************
* STEP 6.4: Prediction error
*******************************************************

capture drop err sq_err
gen err = dep - dep_hat if train == 0
gen sq_err = err^2 if train == 0

*******************************************************
* STEP 6.5: Predictive performance metrics
*******************************************************

* Mean prediction error (bias)
summ err if train == 0

* Mean Squared Error (MSE)
summ sq_err if train == 0

* Root Mean Squared Error (RMSE)
display sqrt(r(mean))

****************************************************
* STEP 6.6: Residuals vs Predicted values (TEST sample)
*********************************************
twoway ///
    scatter err dep_hat if train == 0, ///
    yline(0, lpattern(dash)) ///
    ytitle("Prediction error (Actual − Predicted)") ///
    xtitle("Predicted EURO-D depression") ///
    title("Prediction Errors vs Predicted EURO-D (Test sample)")
