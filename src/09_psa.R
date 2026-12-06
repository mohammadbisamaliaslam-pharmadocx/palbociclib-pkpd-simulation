# =============================================================================
# PROBABILISTIC SENSITIVITY ANALYSIS (09_psa.R)
# Palbociclib TDM decision-analytic model | Seed: 12345 | 10,000 iterations
#
# Model (same structure as 02_simulation_engine.R / 03_sensitivity_analysis.R):
#   ARR          = p_A * (risk_A_base - risk_A_tdm)
#   Net savings  = n * (ARR * p_hosp * hosp_cost - assay_cost)
# where "A" = the patients who receive the TDM-guided dose reduction.
# Everyone else is unaffected by TDM, so they contribute nothing to ARR.
#
# SCENARIO SWITCH (change the one line below, then source the script):
#   "broad"     = Group A, Cmin >= ~75.8 ng/mL, 36.4% of patients reduced
#   "algorithm" = Tiers 4-5 only, Cmin >= 100 ng/mL, 14.3% of patients reduced
#
# Run from the repo root:  source("src/09_psa.R")
# Standalone: it does not depend on objects from earlier scripts, so the
# values below must match 01_model_setup.R and the 07 tier table (check them
# before submission).
# =============================================================================

# Pick the scenario here, or set psa_scenario before sourcing (run.R does this).
if (!exists("psa_scenario")) psa_scenario <- "broad"   # "broad" or "algorithm"
scenario <- psa_scenario

set.seed(12345)

n_iter <- 10000      # PSA iterations
n_pat  <- 1000       # cohort size for reporting (per 1,000 patients)

dir.create("outputs", showWarnings = FALSE)
dir.create("figures", showWarnings = FALSE)

# -----------------------------------------------------------------------------
# SCENARIO PARAMETERS
# broad:     from 01_model_setup.R (Group A baseline 0.95, TDM 0.51, 36.4%)
# algorithm: from the 07 tier table printed by run.R (Tiers 4-5: 143 of 1,000
#            patients; baseline risk about 94.3%, post-TDM risk about 51.5%).
#            These are realised values from one simulated population.
# -----------------------------------------------------------------------------
if (scenario == "broad") {
  m_pA <- 0.364; m_a0 <- 0.95;  m_a1 <- 0.51
  scen_label <- "Broad (Group A, Cmin >= ~75.8)"
} else if (scenario == "algorithm") {
  m_pA <- 0.143; m_a0 <- 0.943; m_a1 <- 0.515
  scen_label <- "Algorithm-consistent (Tiers 4-5, Cmin >= 100)"
} else {
  stop("scenario must be 'broad' or 'algorithm'")
}

# -----------------------------------------------------------------------------
# DISTRIBUTION HELPERS
# -----------------------------------------------------------------------------
# Beta from a mean and an effective sample size (larger ess = tighter)
rbeta_m <- function(n, mean, ess) rbeta(n, mean * ess, (1 - mean) * ess)

# Gamma from a mean and a standard error
rgamma_m <- function(n, mean, se) rgamma(n, shape = (mean / se)^2, rate = mean / se^2)

# -----------------------------------------------------------------------------
# PARAMETER TABLE
# Spread: costs use the published low/high range as a 95% interval
# (SE = (high - low) / 3.92). Probabilities use an ASSUMED effective sample
# size, because the source papers do not give a distribution for the scenario
# risks. State these as assumptions in the manuscript.
# -----------------------------------------------------------------------------
ess_p    <- 500
ess_a0   <- 300
ess_a1   <- 100
se_cost  <- (35899 - 11337) / 3.92
se_assay <- (500 - 150) / 3.92

par_tbl <- data.frame(
  scenario     = scen_label,
  parameter    = c("Share of patients receiving dose reduction",
                   "Baseline G3/4 risk (reduced patients)",
                   "Post-TDM G3/4 risk (reduced patients)",
                   "Hospitalization cost (USD)",
                   "TDM assay cost per patient (USD)"),
  mean         = c(m_pA, m_a0, m_a1, 22839, 350),
  distribution = c(paste0("Beta (ESS ", ess_p, ")"),
                   paste0("Beta (ESS ", ess_a0, ")"),
                   paste0("Beta (ESS ", ess_a1, ")"),
                   "Gamma (95% range 11,337-35,899)",
                   "Gamma (95% range 150-500)"),
  stringsAsFactors = FALSE
)

# Fraction of G3/4 events that incur the hospitalization cost.
# Base case = 1 (matches the current manuscript model). The section at the
# end of the script varies it.
p_hosp <- 1.0

# -----------------------------------------------------------------------------
# DRAW PARAMETERS AND RUN THE MODEL
# -----------------------------------------------------------------------------
draws <- data.frame(
  p_A        = rbeta_m(n_iter, m_pA, ess_p),
  risk_A_b   = rbeta_m(n_iter, m_a0, ess_a0),
  risk_A_t   = rbeta_m(n_iter, m_a1, ess_a1),
  hosp_cost  = rgamma_m(n_iter, 22839, se_cost),
  assay_cost = rgamma_m(n_iter, 350,   se_assay)
)

draws$ARR <- draws$p_A * (draws$risk_A_b - draws$risk_A_t)
draws$NNT <- ifelse(draws$ARR > 0, 1 / draws$ARR, NA_real_)
draws$cases_prevented <- n_pat * draws$ARR
draws$gross_savings   <- n_pat * draws$ARR * p_hosp * draws$hosp_cost
draws$tdm_cost        <- n_pat * draws$assay_cost
draws$net_savings     <- draws$gross_savings - draws$tdm_cost
draws$ROI_pct         <- 100 * draws$net_savings / draws$tdm_cost
draws$cost_saving     <- draws$net_savings > 0

# -----------------------------------------------------------------------------
# SUMMARY
# -----------------------------------------------------------------------------
q <- function(x) quantile(x, c(0.025, 0.5, 0.975), na.rm = TRUE)
summ <- function(name, x) {
  qq <- q(x)
  data.frame(Outcome = name, Mean = mean(x, na.rm = TRUE),
             Median = qq[[2]], CI_lower_2.5 = qq[[1]], CI_upper_97.5 = qq[[3]])
}

summary_tbl <- rbind(
  summ("ARR (proportion)",                       draws$ARR),
  summ("NNT",                                    draws$NNT),
  summ("Cases prevented per 1,000",              draws$cases_prevented),
  summ("Gross AE savings per 1,000 (USD)",       draws$gross_savings),
  summ("TDM program cost per 1,000 (USD)",       draws$tdm_cost),
  summ("Net savings per 1,000 (USD)",            draws$net_savings),
  summ("ROI (%)",                                draws$ROI_pct)
)
summary_tbl[, -1] <- round(summary_tbl[, -1], 3)

p_cost_saving    <- mean(draws$cost_saving)
p_cost_saving_1m <- mean(draws$net_savings > 1e6)

# Rank correlation of each input with net savings (which inputs drive the spread)
inputs <- c("p_A", "risk_A_b", "risk_A_t", "hosp_cost", "assay_cost")
rank_cor <- sapply(inputs, function(v) cor(draws[[v]], draws$net_savings,
                                           method = "spearman"))

cat("\n==============================================================================\n")
cat(" PROBABILISTIC SENSITIVITY ANALYSIS (09_psa.R)\n")
cat(sprintf(" Scenario: %s\n", scen_label))
cat(sprintf(" %s iterations | Seed 12345 | p_hosp = %.2f\n",
            format(n_iter, big.mark = ","), p_hosp))
cat("==============================================================================\n\n")
print(summary_tbl, row.names = FALSE)
cat(sprintf("\n  P(cost-saving, net savings > 0):      %.1f%% (%d of %d iterations)\n",
            100 * p_cost_saving, sum(draws$cost_saving), n_iter))
cat(sprintf("  P(net savings > $1M per 1,000):       %.1f%%\n", 100 * p_cost_saving_1m))
cat(sprintf("  Iterations with ARR <= 0:             %d\n", sum(draws$ARR <= 0)))
cat("\n  Spearman correlation with net savings:\n")
print(round(sort(rank_cor, decreasing = TRUE), 3))

# -----------------------------------------------------------------------------
# HOSPITALIZATION-FRACTION THRESHOLD ANALYSIS
# Re-prices each iteration assuming only a fraction of G3/4 events carry the
# hospitalization cost.
# -----------------------------------------------------------------------------
p_grid <- c(1, 0.75, 0.5, 0.25, 0.10, 0.05)
hosp_tbl <- do.call(rbind, lapply(p_grid, function(p) {
  net <- n_pat * (draws$ARR * p * draws$hosp_cost - draws$assay_cost)
  data.frame(p_hosp = p,
             mean_net = round(mean(net)),
             lower = round(unname(quantile(net, 0.025))),
             upper = round(unname(quantile(net, 0.975))),
             P_cost_saving = round(100 * mean(net > 0), 1))
}))
be_p <- mean(draws$assay_cost) / mean(draws$ARR * draws$hosp_cost)

cat("\n  HOSPITALIZATION-FRACTION THRESHOLD ANALYSIS:\n")
print(hosp_tbl, row.names = FALSE)
cat(sprintf("\n  Approximate break-even: TDM saves money if about %.0f%% or more of G3/4 events\n  carry the hospitalization cost.\n",
            100 * be_p))

# -----------------------------------------------------------------------------
# OUTPUT FILES (names carry the scenario so the two runs do not overwrite)
# -----------------------------------------------------------------------------
tag <- scenario
write.csv(par_tbl,     paste0("outputs/09_PSA_Parameters_", tag, ".csv"),       row.names = FALSE)
write.csv(summary_tbl, paste0("outputs/09_PSA_Summary_", tag, ".csv"),          row.names = FALSE)
write.csv(draws,       paste0("outputs/09_PSA_Iterations_", tag, ".csv"),       row.names = FALSE)
write.csv(hosp_tbl,    paste0("outputs/09_PSA_Hosp_Fraction_", tag, ".csv"),    row.names = FALSE)

png(paste0("figures/09_PSA_Net_Savings_", tag, ".png"), width = 1800, height = 1200, res = 200)
hist(draws$net_savings / 1e6, breaks = 60, col = "grey80", border = "white",
     main = paste0("PSA: net savings per 1,000 patients (", tag, ")"),
     xlab = "Net savings (USD millions)")
abline(v = mean(draws$net_savings) / 1e6, lwd = 2)
abline(v = 0, lty = 2)
legend("topright", legend = c("Mean", "Break-even"), lwd = c(2, 1), lty = c(1, 2), bty = "n")
dev.off()

png(paste0("figures/09_PSA_Scatter_ARR_Cost_", tag, ".png"), width = 1800, height = 1200, res = 200)
plot(100 * draws$ARR, draws$net_savings / 1e6, pch = 16, cex = 0.3,
     col = rgb(0, 0, 0, 0.15), xlab = "Absolute risk reduction (%)",
     ylab = "Net savings per 1,000 (USD millions)",
     main = paste0("PSA: ARR vs net savings (", tag, ")"))
abline(h = 0, lty = 2)
dev.off()

cat("\n  Output files (suffix _", tag, "):\n", sep = "")
cat("    outputs/09_PSA_Parameters, _Summary, _Iterations, _Hosp_Fraction (.csv)\n")
cat("    figures/09_PSA_Net_Savings, _Scatter_ARR_Cost (.png)\n")
cat("==============================================================================\n")

