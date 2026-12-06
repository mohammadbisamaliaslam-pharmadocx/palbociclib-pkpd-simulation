# Palbociclib TDM: A PALOMA-2-Calibrated Pharmacoeconomic Decision-Analytic Model

**Author:** Mohammad Bisam Ali Aslam, PharmD Candidate (Year 3)
**Affiliation:** Akhtar Saeed College of Pharmacy (ASCP), University of the Punjab, Rawalpindi, Pakistan
**Supervisor:** Dr. Zubair Anwar
**ORCID:** 0009-0001-2000-0417
**GitHub:** https://github.com/mohammadbisamaliaslam-pharmadocx/palbociclib-pkpd-simulation
**License:** MIT | **Version:** 2.0 | **Date:** December 2026

---

> **This is a proof-of-concept pharmacoeconomic scenario model.**
> Results are model-derived projections under stated assumptions — not clinical
> trial evidence. See [LIMITATIONS.md](LIMITATIONS.md) for full disclosure.
> Version 2.0 corrects parameter errors and hardcoded sensitivity values
> present in v1.0. See [METHODS.md](METHODS.md) Section 8 for the complete
> change log.

---

## Executive Summary

This repository implements a **two-component scenario-based pharmacoeconomic
decision-analytic model** evaluating the clinical and economic impact of
Therapeutic Drug Monitoring (TDM)-guided palbociclib dosing in patients with
HR+/HER2− metastatic breast cancer.

The model is calibrated to PALOMA-2 trial outcomes (Finn et al. 2016
[PMID:27959613]) and built on literature-verified population pharmacokinetic
parameters (Royer et al. 2021 [PMID:33668400]) and pharmacodynamic parameters
(Courlet et al. 2022 [PMID:35890213]). The TDM intervention framework replicates
the 5-tier Cmin classification system of Leenhardt et al. 2022 [PMID:35397465].

Two dose-reduction scenarios are reported side by side (see
[Dose-Reduction Scenarios](#dose-reduction-scenarios)):

- **Scenario 1 (base case):** dose reduction for the 36.4% of patients with the
  highest exposure, matching the pooled PALOMA dose-modification rate.
- **Scenario 2 (algorithm-restricted):** dose reduction only where the 5-tier
  algorithm says REDUCE (Cmin ≥ 100 ng/mL, 14.3% of patients).

A probabilistic sensitivity analysis (10,000 iterations) is run for both
scenarios.

Core parameters trace to a single source of truth (`data/parameters.RData`).
The one-way and two-way sensitivity values are computed analytically.
`src/09_psa.R` is standalone: its base-case inputs (costs, scenario risks) are
written into the script and must be kept in sync with `01_model_setup.R`, and
its Scenario 2 inputs are taken from the script 07 tier table.
Reproducibility: `set.seed(12345)`.

---

## Key Results (Scenario 1, base case; n = 1,000 virtual patients, seed = 12345)

| Outcome | Value | Reference |
|---------|-------|-----------|
| Mean Cmin (PK model) | 69.9 ng/mL | Published: 74.1 ng/mL (Leenhardt 2022) |
| Baseline G3/4 Neutropenia | **66.0%** | PALOMA-2 target: 66.4% ✓ |
| TDM-Guided G3/4 Risk | **50.4%** | Model |
| Absolute Risk Reduction (ARR) | **15.6%** | Model |
| Number Needed to Treat (NNT) | **6.4** | Leenhardt 2022 observed: 6.3 ✓ |
| Cases Prevented per 1,000 Patients | **156** | Model |
| Dose Reduction Rate | **36.4%** | PALOMA-2: 36.4% ✓ |
| Gross AE Savings (1,000 patients) | **$3,563,045** | Dulisse & Cosler 2012 |
| TDM Programme Cost (1,000 patients) | **$350,000** | $350/patient, LC-MS/MS |
| **Net Savings (1,000 patients)** | **$3,213,045** | Primary outcome |
| Savings per Patient | **$3,213** | Model |
| ROI on TDM Investment | **918%** | Model |
| Break-even ARR | **1.5%** | Two-way SA |
| Two-way SA positive scenarios | **100/100** | 10×10 grid |
| Validation tests passed | **9/9** | Three-tier framework |

---

## Dose-Reduction Scenarios

The model's result depends on **who receives the TDM-guided dose reduction**.
Two scenarios are defined, and both are computed from the same simulated
population (`src/10_scenario_comparison.R`).

| Metric | Scenario 1 — Base case | Scenario 2 — Algorithm-restricted |
|--------|------------------------|-----------------------------------|
| Definition | Dose reduction for the 36.4% of patients with the highest exposure (Cmin ≥ ~75.8 ng/mL), matching the pooled PALOMA dose-modification rate | Dose reduction only for patients the 5-tier algorithm labels REDUCE (Tiers 4–5, Cmin ≥ 100 ng/mL) |
| Patients dose-reduced | 364 (36.4%) | 143 (14.3%) |
| ARR | **15.6%** | **6.1%** |
| NNT | **6.4** | **16.3** |
| Cases prevented per 1,000 | 156 | 61 |
| Net savings per 1,000 | **$3,213,045** | **$1,047,827** |
| ROI | 918% | 299% |

**Notes:**

- The 75.8 ng/mL cut-point in Scenario 1 is **not a clinical threshold**. It is
  the Cmin above which 36.4% of simulated patients fall, chosen to match the
  pooled PALOMA dose-modification rate. The clinically defined threshold is
  100 ng/mL (Scenario 2).
- 221 of the 364 patients in Scenario 1 are labelled CONTINUE by the algorithm
  (Tier 3, Cmin 70–100 ng/mL). That is why Scenario 2 gives a smaller benefit.
- Net savings depend strongly on the Cmin cut-off used for dose reduction
  (`outputs/10_Threshold_Table.csv`):

| Reduce if Cmin ≥ (ng/mL) | Patients reduced | ARR | NNT | Net savings per 1,000 |
|--------------------------|------------------|-----|-----|-----------------------|
| 75.8 | 364 | 15.7% | 6.3 | $3,246,825 |
| 80 | 310 | 13.4% | 7.5 | $2,705,602 |
| 90 | 209 | 9.0% | 11.2 | $1,696,315 |
| **100** | **143** | **6.1%** | **16.3** | **$1,047,827** |
| 125 | 50 | 2.2% | 46.4 | $142,566 |
| 150 | 21 | 0.9% | 112.0 | −$146,093 |

The 75.8 row is computed at patient level and differs slightly from the
engine's expected-value result of $3,213,045.

---

## Probabilistic Sensitivity Analysis

`src/09_psa.R` runs 10,000 iterations (seed 12345) for each scenario. Each
iteration draws the inputs below and recomputes ARR, NNT and net savings.

| Input | Scenario 1 mean | Scenario 2 mean | Distribution |
|-------|-----------------|-----------------|--------------|
| Share of patients dose-reduced | 0.364 | 0.143 | Beta (effective sample size 500, assumed) |
| Baseline G3/4 risk, reduced patients | 0.95 | 0.943 | Beta (ESS 300, assumed) |
| Post-TDM G3/4 risk, reduced patients | 0.51 | 0.515 | Beta (ESS 100, assumed) |
| Hospitalization cost (USD) | 22,839 | 22,839 | Gamma, 95% range $11,337–$35,899 |
| TDM assay cost per patient (USD) | 350 | 350 | Gamma, 95% range $150–$500 |

The effective sample sizes are analyst assumptions, because the source papers
do not report distributions for the scenario risks. The Scenario 2 means are
realised values from one simulated population (script 07 tier table).

| Per 1,000 patients | Scenario 1 | Scenario 2 |
|--------------------|------------|------------|
| ARR, mean (95% interval) | 16.0% (12.0–20.3) | 6.1% (4.3–8.2) |
| NNT, median (95% interval) | 6.3 (4.9–8.3) | 16.5 (12.2–23.3) |
| **Net savings, mean (95% interval)** | **$3.33M ($1.48M–$5.84M)** | **$1.05M ($0.30M–$2.11M)** |
| ROI, median (95% interval) | 939% (363–2,204) | 296% (73–801) |
| **P(cost-saving)** | **100%** (10,000/10,000) | **99.9%** (9,994/10,000) |
| Largest driver of net savings (Spearman) | Hospitalization cost (0.895) | Hospitalization cost (0.830) |

The PSA mean for Scenario 1 ($3.33M) is above the engine value ($3.21M) because
the PSA is centred on the analytic ARR (16.0%) rather than the realised ARR
(15.6%).

### Hospitalization-Cost Assumption

The base case applies the $22,839 cost to **every** G3/4 neutropenia event.
Palbociclib neutropenia is mostly afebrile, so this is a strong assumption.
`09_psa.R` therefore re-prices each iteration assuming only a fraction of G3/4
events carry the cost:

| Fraction of G3/4 events costly | Scenario 1: mean net savings | Scenario 1: P(cost-saving) | Scenario 2: mean net savings | Scenario 2: P(cost-saving) |
|--------------------------------|------------------------------|----------------------------|------------------------------|----------------------------|
| 100% | $3,325,123 | 100.0% | $1,054,408 | 99.9% |
| 75% | $2,406,519 | 100.0% | $703,490 | 99.5% |
| 50% | $1,487,915 | 100.0% | $352,572 | 94.9% |
| 25% | $569,311 | 98.9% | $1,654 | 48.9% |
| 10% | $18,148 | 53.8% | −$208,896 | 1.5% |
| 5% | −$165,573 | 5.4% | −$279,080 | 0.0% |

TDM remains cost-saving if about **10% or more** of G3/4 events carry the cost
(Scenario 1), or about **25% or more** (Scenario 2).

---

## Model Architecture

### Component 1 — PK Distribution (Mechanistic)

Individual patient Cmin values are computed per-patient using a one-compartment
oral pharmacokinetic model at steady state:

```
Cmin_ss = (D/V_i) × [Ka/(Ka − ke_i)] ×
          [e^(−ke_i×τ)/(1−e^(−ke_i×τ)) − e^(−Ka×τ)/(1−e^(−Ka×τ))]
```

Individual CL/F and V/F are sampled from log-normal distributions using
published IIV parameters (Royer et al. 2021). This produces a population
Cmin distribution with mean 69.9 ng/mL, consistent with the published clinical
median of 74.1 ng/mL (Leenhardt 2022 [PMID:35456675]).

### Component 2 — Scenario Risk Assignment (Calibrated)

Group-level G3/4 risks are assigned by scenario — not computed mechanistically
from the Emax model. This is the correct approach because the Courlet 2022
Emax model (gamma = 0.13) produces <1% variation in P(G3/4) across the
entire clinical Cmin range of 40–150 ng/mL, precluding mechanistic
risk discrimination. See METHODS.md Section 2.3 for the flat-curve
documentation table.

The post-TDM risk reduction is therefore a **scenario assumption** calibrated to
published data. It is not a prediction of the PK/PD model.

The 36.4% intervention rate (Scenario 1) is calibrated to the observed dose
modification rate from pooled PALOMA-1/2/3 (Loibl et al. 2020 [PMC7068918]).

---

## Population PK Parameters

Source: Royer et al. 2021, *Pharmaceuticals* 14(3):181 [PMID:33668400]
Real-world TDM study, n = 124 patients, 151 samples, 500-replicate bootstrap.

| Parameter | Value | IIV (CV%) | PMID |
|-----------|-------|-----------|------|
| CL/F (apparent oral clearance) | 58.3 L/h | 31.3% | 33668400 |
| V/F (apparent volume) | 1,580 L | 40.0% | 33668400 |
| Ka (absorption rate constant) | 0.187 h⁻¹ | — | 33668400 |
| F (oral bioavailability) | 0.46 | — | FDA label |

Cross-source validation: CL/F = 58.3 L/h is within the published adult range
of 58.3–67.0 L/h across five independent sources (MAPE = 6.8%; threshold <20%).

---

## Pharmacodynamic Parameters

Source: Courlet et al. 2022, *Pharmaceutics* 14(7):1317 [PMID:35890213]

Emax model: `P(G3/4) = E0 + Emax × [Cmin^γ / (EC50^γ + Cmin^γ)]`

| Parameter | Value | Notes | PMID |
|-----------|-------|-------|------|
| E0 (baseline risk) | 0.66 | Calibrated to PALOMA-2 | 27959613 |
| Emax | 0.22 (95% CI: 0.19–0.25) | Max additional increment | 35890213 |
| EC50 | 40.1 ng/mL | Fixed from literature | 35890213 |
| γ (Hill coefficient) | 0.13 | Near-flat curve | 35890213 |

All PD outputs verified on valid probability scale (0–1).
Maximum possible P(G3/4) = E0 + Emax = 0.88 (88%). ✓

---

## TDM Algorithm — 5-Tier Classification

Source: Leenhardt et al. 2022 [PMID:35397465]

| Tier | Cmin Range | Label | Recommendation | G3/4 Risk |
|------|-----------|-------|---------------|-----------|
| 1 | <40 ng/mL | Sub-therapeutic | Evaluate adherence | 22% |
| 2 | 40–70 ng/mL | Low-therapeutic | Continue 125 mg | 38% |
| 3 | 70–100 ng/mL | **Optimal ★** | Continue 125 mg | 50% |
| 4 | 100–150 ng/mL | High-therapeutic | **Reduce to 100 mg** | 66% |
| 5 | >150 ng/mL | Supratherapeutic | **Reduce/hold; check DDIs** | 78% |

**Sampling:** Cycle 2, Day 15 (steady-state trough, pre-dose)
**Assay:** LC-MS/MS validated (LOQ ≤ 1 ng/mL); cost $350/sample

In the simulated population (n = 1,000): Tier 1, 132 patients (13.2%);
Tier 2, 435 (43.5%); Tier 3, 290 (29.0%); Tier 4, 122 (12.2%); Tier 5,
21 (2.1%). The algorithm recommends dose reduction for 143 patients (14.3%).

---

## Cost Model

**Hospitalization cost:** $22,839 per Grade 3/4 event
Source: Dulisse & Cosler 2012 [PMC3440789] — correctly attributed in v2.0.
Applied as a **probability-weighted composite expected value** per patient
(= P(G3/4) × $22,839), representing the management burden of Grade 3/4
neutropenia inclusive of outpatient and inpatient components.

Note: Palbociclib-induced G3/4 neutropenia is predominantly afebrile
(<2% febrile NP across PALOMA trials). The composite cost approach assumes
every G3/4 event carries the full cost; this assumption is tested in the
[Hospitalization-Cost Assumption](#hospitalization-cost-assumption) analysis.

**Sensitivity range:** $11,337 (Kuderer 2015 ASH, breast-specific) to
$35,899 (Flanigan et al. 2024 [PMID:38777864], most recent real-world).

**TDM assay cost:** $350 per patient (range $150–$500).

---

## Repository Structure

```
palbociclib-pkpd-simulation/
├── run.R                              # Master script — runs all 11 steps in order
├── src/
│   ├── 01_model_setup.R           # Single source of truth — all parameters
│   ├── 02_simulation_engine.R     # Monte Carlo; PK distribution; scenario risks
│   ├── 03_sensitivity_analysis.R  # One-way (tornado) + two-way (heatmap)
│   ├── 04_report_generator.R      # Markdown report; paste-ready Results text
│   ├── 05_data_import.R           # PALOMA reference; PK literature; AE costs
│   ├── 06_validation.R            # Three-tier validation framework; figures
│   ├── 07_tdm_algorithm.R         # 5-tier classifier; exposure-response figures
│   ├── 08_cost_visualisation.R    # Cost breakdown; waterfall; NNT infographic
│   ├── 09_psa.R                   # Probabilistic sensitivity analysis (both scenarios)
│   └── 10_scenario_comparison.R   # Scenario 1 vs 2; Cmin threshold table
├── data/
│   └── parameters.RData           # Single source of truth (auto-generated)
├── outputs/                       # CSV results (auto-generated; regenerate with run.R)
├── figures/                       # Publication-ready figures (auto-generated)
├── DESCRIPTION                    # R package metadata
├── METHODS.md                     # Full methodology documentation
├── LIMITATIONS.md                 # Transparency and limitations statement
└── README.md                      # This file
```

---

## Quick Start

```r
# Run the full pipeline (11 steps, about 20 seconds)
source("run.R")
```

Run from the project root (the folder containing `run.R`).

To run a single PSA scenario by hand:

```r
psa_scenario <- "broad"       # Scenario 1 (base case); or "algorithm" for Scenario 2
source("src/09_psa.R")
rm(psa_scenario)
```

PSA outputs are written with a `_broad` or `_algorithm` suffix
(`outputs/09_PSA_*`, `figures/09_PSA_*`). `src/10_scenario_comparison.R` needs
`outputs/07_TDM_Classified_Population.csv`, so run `run.R` (or scripts 01–07)
first.

**Requirements:** Base R ≥ 4.0.0. No tidyverse required for core scripts.

---

## Three-Tier Validation (9/9 PASS)

| Tier | Test | Result |
|------|------|--------|
| Tier 1 — PK | Mean Cmin vs Leenhardt 2022 | PASS (69.9 vs 74.1 ng/mL) |
| Tier 1 — PK | IQR width consistency | PASS |
| Tier 1 — PK | CV% range | PASS |
| Tier 1 — PK | Median Cmin | PASS |
| Tier 2 — Calibration | Baseline G3/4 (target 66.4%) | PASS (66.0%) |
| Tier 2 — Calibration | NNT (target 6.3) | PASS (6.4) |
| Tier 2 — Calibration | Dose modification rate (target 36.4%) | PASS (36.4%) |
| Tier 2 — Calibration | ARR | PASS (derived) |
| Tier 3 — Cross-source | CL/F MAPE across 5 sources (<20%) | PASS (6.8%) |

The Tier 2 calibration targets apply to Scenario 1. In Scenario 2 the NNT is
16.3, because fewer patients are dose-reduced.

**External check** (`05_data_import.R`): against a cohort reconstructed from
published Leenhardt 2022 summary statistics (n = 58), the Emax model's mean
predicted G3/4 risk (77.5%) differs from the observed rate (62.1%) by
15.4 percentage points. This is reported as a limitation.

---

## Conference Presentations

| Conference | Status | Abstract |
|-----------|--------|---------|
| ASHP Midyear Clinical Meeting 2026 | Submitted | Abstract ID: 2495462 |
| ACoP Annual Meeting 2026, Maryland | Withdrawn | Proposal ID: 2354016 |
| CETPS 2026 | ✅ Accepted | Best Poster |
| NIHC 2026, NUST | ✅ Accepted | Domestic poster |

---

## Sensitivity Analysis Summary

**One-way SA (6 parameters, computed; net savings per 1,000 patients):**

| Parameter | Lowest | Base | Highest |
|-----------|--------|------|---------|
| Hospitalization cost ($11,337–$35,899) | $1.42M | $3.21M | $5.25M |
| ARR magnitude (8%–24%) | $1.48M | $3.21M | $5.13M |
| TDM assay cost ($150–$500) | $3.06M | $3.21M | $3.41M |
| Baseline G3/4 risk | $0.46M | $3.21M | $4.57M |
| Dose modification rate | $2.66M | $3.21M | $3.67M |
| Post-TDM G3/4 risk | $1.49M | $3.21M | $5.60M |

Ranges for the last three parameters are in `outputs/03_One_Way_SA.csv`.

**Two-way SA (10×10 grid = 100 scenarios):**
- Variables: Hospitalization cost ($11,337–$35,899) × ARR (8%–24%)
- Break-even ARR = **1.5%** at base hospitalization cost ($22,839)
- Positive savings: **100% of 100 scenarios**

**Probabilistic SA:** see [Probabilistic Sensitivity Analysis](#probabilistic-sensitivity-analysis).

---

## Key Limitations

Full disclosure is in [LIMITATIONS.md](LIMITATIONS.md). The main points for
interpreting the results:

- The post-TDM risk reduction is a calibrated scenario assumption. The Emax
  model is nearly flat across the clinical Cmin range and does not drive the
  results.
- The Emax model's prediction error against the reconstructed external cohort
  is 15.4 percentage points.
- The base case assumes every G3/4 event carries the full hospitalization cost.
  Savings disappear if only about 10% (Scenario 1) or 25% (Scenario 2) of
  events are costly, or fewer.
- Scenario 1's cut-point (about 75.8 ng/mL) reproduces the pooled
  dose-modification rate and is not a clinical threshold. The
  algorithm-restricted Scenario 2 gives about one third of the savings.
- PSA distribution widths for the probability inputs are analyst assumptions.
- The validation cohort is reconstructed from published summary statistics.
  There is no patient-level validation data.

---

## Primary Citations

| Reference | Role in Model | PMID |
|-----------|--------------|------|
| Royer et al. *Pharmaceuticals* 2021 | PK parameters | 33668400 |
| Courlet et al. *Pharmaceutics* 2022 | PD parameters (Emax) | 35890213 |
| Leenhardt et al. *Pharmaceutics* 2022 | Cmin validation cohort | 35456675 |
| Leenhardt et al. *Ther Drug Monit* 2022 | TDM thresholds; NNT=6.3 | 35397465 |
| Finn et al. *NEJM* 2016 (PALOMA-2) | Baseline calibration target | 27959613 |
| Loibl et al. *Breast Cancer Res Treat* 2020 | Dose modification rate | PMC7068918 |
| Dulisse & Cosler *J Oncol Pract* 2012 | Hospitalization cost | PMC3440789 |
| Flanigan et al. *Support Care Cancer* 2024 | SA upper cost bound | 38777864 |

---

## Citation

If you use this repository, please cite:

> Aslam MBA. Palbociclib Therapeutic Drug Monitoring: A PALOMA-2-Calibrated
> Pharmacoeconomic Decision-Analytic Model with Three-Tier Validation.
> [Under preparation for peer-reviewed submission, 2026]
> Repository: https://github.com/mohammadbisamaliaslam-pharmadocx/palbociclib-pkpd-simulation
> Version: 2.0 | DOI: [pending]

---

## AI Tools Disclosure

Claude (Anthropic) was used for code review, parameter verification,
documentation, sensitivity analysis design, and the PSA and scenario-comparison
scripts (`09_psa.R`, `10_scenario_comparison.R`). Perplexity AI and Grammarly
were used for reference verification and grammar checking.
All pharmacometric decisions, parameter selection, model design, and scientific
interpretation are the sole responsibility of the primary author.
