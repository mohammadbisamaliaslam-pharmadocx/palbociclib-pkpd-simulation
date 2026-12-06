# =============================================================================
# SCENARIO COMPARISON (10_scenario_comparison.R)
# Palbociclib TDM decision-analytic model
#
# Purpose: show the net savings under different rules for WHO gets the
# TDM-guided dose reduction, using the same simulated population every time.
#
#   1. Engine headline        - reproduces 02_simulation_engine.R (check row)
#   2. Broad scenario         - Group A only (Cmin >= ~75.8 ng/mL, 36.4%)
#   3. Algorithm-consistent   - only patients the 07 algorithm labels REDUCE
#                               (Tiers 4-5, Cmin >= 100 ng/mL)
#
# Everyone is monitored in every scenario, so the assay cost applies to all
# patients. Only the patients who actually get a dose reduction receive the
# TDM-arm risk; everyone else keeps their baseline risk.
#
# Run from the repo root AFTER run.R (needs outputs/07_TDM_Classified_Population.csv):
#   source("src/10_scenario_comparison.R")
# =============================================================================

hosp_cost  <- 22839   # must match 01_model_setup.R
assay_cost <- 350     # must match 01_model_setup.R

infile <- "outputs/07_TDM_Classified_Population.csv"
if (!file.exists(infile)) stop("Run run.R first: ", infile, " not found.")

x <- read.csv(infile, stringsAsFactors = FALSE)
n <- nrow(x)

needed <- c("tdm_eligible", "risk_baseline", "risk_tdm",
            "cmin_baseline_ngmL", "tdm_action", "net_saving_ind_usd")
missing_cols <- setdiff(needed, names(x))
if (length(missing_cols) > 0) stop("Missing columns: ", paste(missing_cols, collapse = ", "))

dir.create("outputs", showWarnings = FALSE)
dir.create("figures", showWarnings = FALSE)

# -----------------------------------------------------------------------------
# One scenario = a logical vector saying who gets the dose reduction
# -----------------------------------------------------------------------------
run_scenario <- function(reduced, label) {
  risk_tdm_arm <- ifelse(reduced, x$risk_tdm, x$risk_baseline)
  arr      <- mean(x$risk_baseline) - mean(risk_tdm_arm)
  scale    <- 1000 / n
  gross    <- sum((x$risk_baseline - risk_tdm_arm) * hosp_cost) * scale
  tdm_cost <- n * assay_cost * scale
  net      <- gross - tdm_cost
  data.frame(
    Scenario                 = label,
    n_reduced                = sum(reduced),
    pct_reduced              = round(100 * mean(reduced), 1),
    baseline_risk_pct        = round(100 * mean(x$risk_baseline), 1),
    tdm_risk_pct             = round(100 * mean(risk_tdm_arm), 1),
    ARR_pct                  = round(100 * arr, 1),
    NNT                      = ifelse(arr > 0, round(1 / arr, 1), NA),
    cases_prevented_per_1000 = round(1000 * arr),
    gross_savings_usd        = round(gross),
    tdm_program_cost_usd     = round(tdm_cost),
    net_savings_usd          = round(net),
    ROI_pct                  = round(100 * net / tdm_cost),
    stringsAsFactors = FALSE
  )
}

is_reduce <- grepl("^REDUCE", x$tdm_action)
in_group_a <- x$tdm_eligible == 1

scen <- rbind(
  run_scenario(rep(TRUE, n),  "1. Engine headline (all patients, reproduces 02)"),
  run_scenario(in_group_a,    "2. Broad: Group A only (Cmin >= ~75.8)"),
  run_scenario(is_reduce,     "3. Algorithm-consistent: Tiers 4-5 only (Cmin >= 100)")
)

# -----------------------------------------------------------------------------
# Threshold table: how net savings depend on the Cmin cut-off for reduction.
# Only Group A patients carry a defined TDM-arm risk, so thresholds below the
# Group A cut-point add nothing; the grid starts at the Group A cut-point.
# -----------------------------------------------------------------------------
cut_a <- min(x$cmin_baseline_ngmL[in_group_a])
thr   <- sort(unique(c(round(cut_a, 1), 80, 90, 100, 125, 150)))
thr_tbl <- do.call(rbind, lapply(thr, function(t) {
  r <- run_scenario(in_group_a & x$cmin_baseline_ngmL >= t,
                    paste0("Reduce if Cmin >= ", t))
  r
}))

# -----------------------------------------------------------------------------
# Checks and printout
# -----------------------------------------------------------------------------
cat("\n==============================================================================\n")
cat(" SCENARIO COMPARISON (10_scenario_comparison.R)\n")
cat("==============================================================================\n\n")

cat(sprintf("  Patients: %d | hosp cost $%s | assay cost $%d\n", n,
            format(hosp_cost, big.mark = ","), assay_cost))
cat(sprintf("  Group A cut-point (lowest Cmin in Group A): %.1f ng/mL\n", cut_a))
cat(sprintf("  Patients labelled REDUCE by the algorithm: %d (%.1f%%)\n",
            sum(is_reduce), 100 * mean(is_reduce)))
cat(sprintf("  ...of whom in Group A: %d\n", sum(is_reduce & in_group_a)))
cat(sprintf("  Patients in Group A: %d | in Group A but NOT labelled REDUCE: %d\n\n",
            sum(in_group_a), sum(in_group_a & !is_reduce)))

chk_engine <- sum(x$net_saving_ind_usd) * 1000 / n
cat(sprintf("  CHECK: sum of net_saving_ind_usd = $%s | scenario 1 net = $%s\n",
            format(round(chk_engine), big.mark = ","),
            format(scen$net_savings_usd[1], big.mark = ",")))
if (abs(chk_engine - scen$net_savings_usd[1]) > 5000) {
  warning("Scenario 1 does not reproduce the engine's net savings within $5,000. ",
          "Check hosp_cost and assay_cost against 01_model_setup.R.")
}

cat("\n  SCENARIOS (per 1,000 patients):\n")
print(scen[, c("Scenario", "n_reduced", "ARR_pct", "NNT",
               "cases_prevented_per_1000", "net_savings_usd", "ROI_pct")],
      row.names = FALSE)

cat("\n  THRESHOLD TABLE (Group A patients with Cmin at or above the cut-off):\n")
print(thr_tbl[, c("Scenario", "n_reduced", "ARR_pct", "NNT", "net_savings_usd")],
      row.names = FALSE)

write.csv(scen,    "outputs/10_Scenario_Comparison.csv", row.names = FALSE)
write.csv(thr_tbl, "outputs/10_Threshold_Table.csv",     row.names = FALSE)

png("figures/10_Net_Savings_By_Threshold.png", width = 1800, height = 1200, res = 200)
plot(thr, thr_tbl$net_savings_usd / 1e6, type = "b", pch = 16,
     xlab = "Cmin threshold for dose reduction (ng/mL)",
     ylab = "Net savings per 1,000 (USD millions)",
     main = "Net savings by dose-reduction threshold",
     ylim = c(0, max(thr_tbl$net_savings_usd / 1e6) * 1.1))
abline(h = 0, lty = 2)
dev.off()

cat("\n  Output files:\n")
cat("    outputs/10_Scenario_Comparison.csv\n    outputs/10_Threshold_Table.csv\n")
cat("    figures/10_Net_Savings_By_Threshold.png\n")
cat("==============================================================================\n")

