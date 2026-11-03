# 04b_dm_bandwidth_sensitivity.R
# Sensitivity of the Diebold-Mariano tests to the treatment of serial correlation.
# The main test (04) averages the hourly loss differential within calendar weeks.
# Here the same held-out residuals are also tested hour by hour with Newey-West
# bandwidths of 29 hours (floor(n^(1/3)), the original specification), one week,
# two weeks and 30 days, and with daily means; Weather Model, ERA5-Land vs NARR and
# ERA5-Land vs MERRA2, all 31 BAs.
# Prerequisites: Run 01_load_data.R and 01b_align_samples.R first
# ============================================================

# Locate code/ whether this file is source()d or run with Rscript (any working directory)
CODE_DIR <- local({
  d <- NULL
  for (fr in rev(sys.frames())) {
    if (exists("ofile", envir = fr, inherits = FALSE)) { d <- dirname(get("ofile", envir = fr)); break }
  }
  if (is.null(d) && Sys.getenv("CH3_ROOT") != "") d <- file.path(Sys.getenv("CH3_ROOT"), "code")
  if (is.null(d)) {
    f <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE))
    if (length(f)) d <- dirname(f[1])
  }
  if (is.null(d)) "code" else d
})
source(file.path(CODE_DIR, "00_setup.R"))
source(file.path(CODE_DIR, "functions.R"))

cat("Running DM sensitivity analysis (serial-correlation treatment)...\n")

# Load aligned data
ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))

# Variants: hourly series with an explicit Newey-West bandwidth (hours), or block means
VARIANTS <- list(
  list(variant = "hourly, 29 h",  block = NULL,   max_lag = 29),
  list(variant = "hourly, 1 week", block = NULL,  max_lag = 168),
  list(variant = "hourly, 2 weeks", block = NULL, max_lag = 336),
  list(variant = "hourly, 30 days", block = NULL, max_lag = 720),
  list(variant = "daily means",   block = "day",  max_lag = NULL),
  list(variant = "weekly means (main)", block = "week", max_lag = NULL)
)
COMPARISONS <- list(c("era5", "narr"), c("era5", "merra2"))

results_all <- list(); acf_all <- list()
for (reg in c("east", "west", "ercot")) {
  for (i in sort(unique(ALL_DATA[[reg]]$era5$sf_id))) {
    resid <- lapply(c(era5 = "era5", narr = "narr", merra2 = "merra2"), function(ds)
      heldout_resid(ALL_DATA[[reg]][[ds]][sf_id == i], WEATHER_FORMULA, YEARS))
    for (cmp in COMPARISONS) {
      r1 <- resid[[cmp[1]]]; r2 <- resid[[cmp[2]]]
      stopifnot(identical(r1$week, r2$week))
      d <- r1$resid^2 - r2$resid^2   # hourly loss differential, in time order
      acf_all[[length(acf_all) + 1]] <- data.table(region = reg, BA = i, comparison = paste(cmp, collapse = "_vs_"),
        lag = c(1, 24, 168, 720), acf = as.numeric(acf(d, lag.max = 720, plot = FALSE)$acf[c(1, 24, 168, 720) + 1]))
      for (v in VARIANTS) {
        dm <- dm_test(r1$resid, r2$resid, block = if (is.null(v$block)) NULL else r1[[v$block]],
                      max_lag = v$max_lag)
        results_all[[length(results_all) + 1]] <- data.table(
          region = reg, BA = i, comparison = paste(cmp, collapse = "_vs_"), variant = v$variant,
          test_stat = dm$test_stat, p_value = dm$p_value, loss_diff = dm$mean_loss_diff)
      }
    }
    cat(sprintf("  %s BA%d complete\n", reg, i))
  }
}
results_df <- rbindlist(results_all)
results_df[, variant := factor(variant, levels = sapply(VARIANTS, `[[`, "variant"))]

# --- Autocorrelation of the hourly loss differential (median across BAs) ---
acf_df <- rbindlist(acf_all)
acf_summary <- acf_df[, .(median_acf = median(acf), min_acf = min(acf), max_acf = max(acf)), by = .(comparison, lag)]
cat("\n=== Autocorrelation of the hourly loss differential (lags in hours; across all 31 BAs) ===\n")
print(acf_summary, digits = 3)
fwrite(acf_summary, file.path(TABLE_DIR, "dm_loss_autocorrelation.csv"))

# --- Summary: significant wins (p < 0.05) by variant ---
summary_dm <- results_df[, .(
  first_signif  = sum(loss_diff < 0 & p_value < 0.05, na.rm = TRUE),
  second_signif = sum(loss_diff > 0 & p_value < 0.05, na.rm = TRUE),
  not_signif    = sum(p_value >= 0.05, na.rm = TRUE),
  n_ba = .N), by = .(comparison, variant, region)]
setorder(summary_dm, comparison, variant, region)

cat("\n=== Significant wins by treatment of serial correlation (p < 0.05) ===\n")
cat("first_signif: first dataset (ERA5-Land) significantly better; second_signif: the other\n")
print(summary_dm)

# --- Save ---
fwrite(results_df, file.path(TABLE_DIR, "dm_bandwidth_sensitivity_detail.csv"))
fwrite(summary_dm, file.path(TABLE_DIR, "dm_bandwidth_sensitivity.csv"))

cat("\nDM sensitivity analysis complete.\n")
cat("BA-level detail saved to: dm_bandwidth_sensitivity_detail.csv\n")
cat("Summary saved to: dm_bandwidth_sensitivity.csv\n")
