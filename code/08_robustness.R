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
cat("\n=== Robustness 1: Spline DF sensitivity ===\n")

# Test df = {4, 5, 6, 7, 8} for hour spline (fixing yhour_df)
# Use BA1 in East IC as representative example
df_range <- 4:8
df_results <- list()

for (hdf in df_range) {
  for (ydf in df_range) {
    formula_test <- as.formula(
      paste0("log(demand) ~ trend1 + ns(hour, df = ", hdf,
             ") * ns(yhour, df = ", ydf, ") * factor(weekdaynum) + cdh_18 + hdh_18")
    )

    r2_era5   <- summary(lm(formula_test, data = ALL_DATA$east$era5[sf_id == 1, ]))$adj.r.squared
    r2_narr   <- summary(lm(formula_test, data = ALL_DATA$east$narr[sf_id == 1, ]))$adj.r.squared
    r2_merra2 <- summary(lm(formula_test, data = ALL_DATA$east$merra2[sf_id == 1, ]))$adj.r.squared

    df_results[[paste(hdf, ydf, sep = "_")]] <- data.frame(
      hour_df = hdf, yhour_df = ydf,
      era5 = r2_era5, narr = r2_narr, merra2 = r2_merra2,
      diff_era5_narr = r2_era5 - r2_narr,
      diff_merra2_narr = r2_merra2 - r2_narr,
      stringsAsFactors = FALSE
    )
  }
}

df_df <- do.call(rbind, df_results)
cat("  R² difference (ERA5 - NARR) across spline DF combinations:\n")
cat(sprintf("  Range: [%.5f, %.5f]\n", min(df_df$diff_era5_narr), max(df_df$diff_era5_narr)))
cat(sprintf("  Mean:  %.5f (all positive = ERA5 consistently better)\n",
            mean(df_df$diff_era5_narr)))

fwrite(df_df, file.path(TABLE_DIR, "robustness_spline_df.csv"))

# ============================================================
# Robustness 2: Peak hours vs off-peak performance
# ============================================================
cat("\n=== Robustness 2: Peak vs off-peak hours ===\n")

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

# ============================================================
# Robustness 3: RMSE comparison across all BAs
# ============================================================
cat("\n=== Robustness 3: RMSE comparison (vs R²) ===\n")

insample <- readRDS(file.path(OUT_DIR, "insample_results.RDS"))

# Check that RMSE ranking matches R² ranking
for (reg in c("east", "west")) {
  era5_rmse   <- insample[[paste(reg, "era5", sep="_")]]$rmse[, 2]  # Weather model
  narr_rmse   <- insample[[paste(reg, "narr", sep="_")]]$rmse[, 2]
  merra2_rmse <- insample[[paste(reg, "merra2", sep="_")]]$rmse[, 2]

  era5_r2   <- insample[[paste(reg, "era5", sep="_")]]$adjr2[, 2]
  narr_r2   <- insample[[paste(reg, "narr", sep="_")]]$adjr2[, 2]
  merra2_r2 <- insample[[paste(reg, "merra2", sep="_")]]$adjr2[, 2]

  # Check ranking consistency
  r2_best <- ifelse(era5_r2 > narr_r2 & era5_r2 > merra2_r2, "ERA5",
             ifelse(narr_r2 > merra2_r2, "NARR", "MERRA2"))
  rmse_best <- ifelse(era5_rmse < narr_rmse & era5_rmse < merra2_rmse, "ERA5",
               ifelse(narr_rmse < merra2_rmse, "NARR", "MERRA2"))

  consistent <- sum(r2_best == rmse_best)
  cat(sprintf("  %s IC: R² and RMSE rankings agree for %d/%d BAs\n",
              toupper(reg), consistent, N_BA))
}

# ============================================================
# Robustness 4: Residual autocorrelation
# ============================================================
cat("\n=== Robustness 4: Residual autocorrelation ===\n")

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
