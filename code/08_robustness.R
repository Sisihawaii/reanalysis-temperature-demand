# 08_robustness.R
# Robustness checks to strengthen the paper
# - Different spline degrees of freedom
# - Peak hours vs off-peak performance
# - RMSE comparison (complementary to R²)
# - Residual autocorrelation check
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

cat("Running robustness checks...\n")

# Load aligned data (identical samples across all 3 datasets)
ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))

# ============================================================
# Robustness 1: Sensitivity to spline degrees of freedom
# ============================================================
cat("\n=== Robustness 1: Spline DF sensitivity (all Eastern BAs) ===\n")

# Weather Model with hour-of-day and hour-of-year spline df each in 4..8 (25 combinations),
# for every Eastern BA: in-sample adjusted R2 of ERA5-Land and NARR
df_range <- 4:8
grid <- CJ(BA = 1:N_BA, hour_df = df_range, yhour_df = df_range)
fit_adj_r2 <- function(dt, hdf, ydf) {
  f <- as.formula(paste0("log(demand) ~ trend1 + ns(hour, df = ", hdf, ") * ns(yhour, df = ", ydf,
                         ") * factor(weekdaynum) + cdh_18 + hdh_18"))
  summary(lm(f, data = dt))$adj.r.squared
}
df_df <- rbindlist(parallel::mclapply(seq_len(nrow(grid)), function(k) {
  setDTthreads(1)
  g <- grid[k]
  data.table(g, era5 = fit_adj_r2(ALL_DATA$east$era5[sf_id == g$BA], g$hour_df, g$yhour_df),
                narr = fit_adj_r2(ALL_DATA$east$narr[sf_id == g$BA], g$hour_df, g$yhour_df))
}, mc.cores = max(1, parallel::detectCores() - 2)))
stopifnot(nrow(df_df) == nrow(grid))
df_df[, diff_era5_narr := era5 - narr]
setorder(df_df, BA, hour_df, yhour_df)

cat(sprintf("  ERA5-Land - NARR adjusted R2 > 0 in %d of %d BA x df combinations (range %.5f to %.5f)\n",
            sum(df_df$diff_era5_narr > 0), nrow(df_df), min(df_df$diff_era5_narr), max(df_df$diff_era5_narr)))
cat("  By df combination (number of the 15 BAs with ERA5-Land ahead, mean difference):\n")
print(df_df[, .(n_positive = sum(diff_era5_narr > 0), mean_diff = round(mean(diff_era5_narr), 5)),
            by = .(hour_df, yhour_df)])
cat("  By BA (number of the 25 combinations with ERA5-Land ahead):\n")
print(df_df[, .(n_positive = sum(diff_era5_narr > 0), min_diff = round(min(diff_era5_narr), 5)), by = BA])

fwrite(df_df, file.path(TABLE_DIR, "robustness_spline_df.csv"))

# ============================================================
# Robustness 2: Peak hours vs off-peak performance
# ============================================================
cat("\n=== Robustness 2: Peak vs off-peak hours ===\n")

# In-sample check, not reported in the paper (the paper's peak-hour results are held-out
# subsamples in 08b and the perturbation responses in 11).
# Define peak hours (typically 11am-8pm) and off-peak
peak_hours <- 11:20
offpeak_hours <- c(0:10, 21:23)

peak_results <- list()

for (reg in c("east", "west")) {
  for (ds in c("era5", "narr", "merra2")) {
    dt <- ALL_DATA[[reg]][[ds]]

    for (i in 1:N_BA) {
      ba_data <- dt[sf_id == i, ]

      # Fit model on all data
      fit <- lm(WEATHER_FORMULA, data = ba_data)

      # Evaluate on peak and off-peak separately
      pred_all <- predict(fit, ba_data)
      res_all <- log(ba_data$demand) - pred_all

      peak_idx <- ba_data$hour %in% peak_hours
      offpeak_idx <- ba_data$hour %in% offpeak_hours

      rmse_peak    <- sqrt(mean(res_all[peak_idx]^2))
      rmse_offpeak <- sqrt(mean(res_all[offpeak_idx]^2))

      peak_results[[paste(reg, ds, i, sep = "_")]] <- data.frame(
        BA = i, region = reg, dataset = ds,
        rmse_peak = rmse_peak, rmse_offpeak = rmse_offpeak,
        stringsAsFactors = FALSE
      )
    }
  }
}

peak_df <- do.call(rbind, peak_results)

# Summary
peak_summary <- peak_df %>%
  group_by(region, dataset) %>%
  summarize(
    mean_rmse_peak = mean(rmse_peak),
    mean_rmse_offpeak = mean(rmse_offpeak),
    .groups = "drop"
  )

cat("  Average RMSE by time-of-day:\n")
print(as.data.frame(peak_summary))

# Compute difference vs NARR for peak/offpeak
peak_wide <- peak_df %>%
  pivot_wider(id_cols = c(BA, region),
              names_from = dataset,
              values_from = c(rmse_peak, rmse_offpeak))

if (all(c("rmse_peak_era5", "rmse_peak_narr") %in% names(peak_wide))) {
  peak_wide$peak_diff <- peak_wide$rmse_peak_era5 - peak_wide$rmse_peak_narr
  peak_wide$offpeak_diff <- peak_wide$rmse_offpeak_era5 - peak_wide$rmse_offpeak_narr

  cat("\n  ERA5 vs NARR RMSE difference (negative = ERA5 better):\n")
  cat(sprintf("    Peak hours:     mean=%.5f\n", mean(peak_wide$peak_diff)))
  cat(sprintf("    Off-peak hours: mean=%.5f\n", mean(peak_wide$offpeak_diff)))
}

fwrite(peak_df, file.path(TABLE_DIR, "robustness_peak_offpeak.csv"))

# (In-sample R2 and RMSE rankings always agree: same outcome, sample and number of parameters.)

# ============================================================
# Robustness 3: Residual autocorrelation
# ============================================================
cat("\n=== Robustness 3: Residual autocorrelation ===\n")

# Check if residual autocorrelation differs across datasets
# (relevant for DM test validity)
acf_results <- list()

for (ds in c("era5", "narr", "merra2")) {
  ba_data <- ALL_DATA$east[[ds]][sf_id == 1, ]
  fit <- lm(WEATHER_FORMULA, data = ba_data)
  res <- resid(fit)

  # First-order autocorrelation
  acf1 <- cor(res[-length(res)], res[-1])
  acf_results[[ds]] <- acf1
  cat(sprintf("  %s BA1 East: AR(1) autocorrelation = %.4f\n", toupper(ds), acf1))
}

cat("  (High autocorrelation motivates HAC standard errors in DM tests)\n")

# --- Save all robustness results ---
robustness <- list(
  spline_df = df_df,
  peak_offpeak = peak_df,
  acf = acf_results
)
saveRDS(robustness, file.path(OUT_DIR, "robustness_results.RDS"))

cat("\nRobustness checks complete. Results saved to output/\n")
