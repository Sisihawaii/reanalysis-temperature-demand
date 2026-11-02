# 02b_optimal_splines_comparison.R
# Re-run the R² comparison using:
#   (a) The published paper's BA-specific optimal splines (instead of fixed df=5)
#   (b) Aligned samples (identical observations across all 3 datasets)
#   (c) "Marginal weather contribution" metric
# Prerequisites: Run 01b_align_samples.R first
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

cat("Running comparison with optimal splines and aligned samples...\n\n")

# Load aligned data and optimal splines
ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))
SPLINES_OPT <- readRDS(file.path(OUT_DIR, "splines_optimal.RDS"))

# ============================================================
# Analysis with BA-specific optimal splines
# ============================================================

regions  <- c("east", "west")
datasets <- c("era5", "narr", "merra2")

results_opt <- list()

for (reg in regions) {
  cat(sprintf("=== %s Interconnect (Optimal Splines) ===\n", toupper(reg)))

  for (ds in datasets) {
    dt <- ALL_DATA[[reg]][[ds]]

    adjr2_base    <- numeric(N_BA)
    adjr2_weather <- numeric(N_BA)
    adjr2_climate <- numeric(N_BA)
    rmse_base     <- numeric(N_BA)
    rmse_weather  <- numeric(N_BA)
    rmse_climate  <- numeric(N_BA)

    for (i in 1:N_BA) {
      ba_data <- dt[sf_id == i, ]

      # Get BA-specific optimal DF
      hdf <- SPLINES_OPT[[reg]]$hour_df[i]
      ydf <- SPLINES_OPT[[reg]]$yhour_df[i]

      # Build formulas with optimal DF
      f_base <- as.formula(paste0(
        "log(demand) ~ trend1 + ns(hour, df=", hdf,
        ") * ns(yhour, df=", ydf, ") * factor(weekdaynum)"))
      f_weather <- as.formula(paste0(
        "log(demand) ~ trend1 + ns(hour, df=", hdf,
        ") * ns(yhour, df=", ydf, ") * factor(weekdaynum) + cdh_18 + hdh_18"))
      f_climate <- as.formula(paste0(
        "log(demand) ~ trend1 + ns(hour, df=", hdf,
        ") * ns(yhour, df=", ydf, ") * factor(weekdaynum) + cdh_18 + hdh_18 + climH + climC"))

      fit_b <- lm(f_base, data = ba_data)
      fit_w <- lm(f_weather, data = ba_data)
      fit_c <- lm(f_climate, data = ba_data)

      adjr2_base[i]    <- summary(fit_b)$adj.r.squared
      adjr2_weather[i] <- summary(fit_w)$adj.r.squared
      adjr2_climate[i] <- summary(fit_c)$adj.r.squared
      rmse_base[i]     <- sqrt(mean(resid(fit_b)^2))
      rmse_weather[i]  <- sqrt(mean(resid(fit_w)^2))
      rmse_climate[i]  <- sqrt(mean(resid(fit_c)^2))
    }

    results_opt[[paste(reg, ds, sep = "_")]] <- data.frame(
      BA = 1:N_BA,
      base_r2 = adjr2_base,
      weather_r2 = adjr2_weather,
      climate_r2 = adjr2_climate,
      base_rmse = rmse_base,
      weather_rmse = rmse_weather,
      climate_rmse = rmse_climate,
      region = reg,
      dataset = ds,
      stringsAsFactors = FALSE
    )
  }
}

# ============================================================
# Compute the marginal weather contribution metric
# ============================================================
cat("\n=== Marginal Weather Contribution ===\n")
cat("Metric: % of unexplained variance (1 - baseline_R2) closed by adding weather\n\n")

for (reg in regions) {
  cat(sprintf("--- %s IC ---\n", toupper(reg)))
  cat(sprintf("%-4s  %-10s  %-10s  %-10s  %-10s  %-12s  %-12s\n",
              "BA", "Base R2", "ERA5 R2", "NARR R2", "MERRA2 R2",
              "ERA5 %closed", "NARR %closed"))

  era5_res   <- results_opt[[paste(reg, "era5", sep = "_")]]
  narr_res   <- results_opt[[paste(reg, "narr", sep = "_")]]
  merra2_res <- results_opt[[paste(reg, "merra2", sep = "_")]]

  pct_closed_era5   <- numeric(N_BA)
  pct_closed_narr   <- numeric(N_BA)
  pct_closed_merra2 <- numeric(N_BA)

  for (i in 1:N_BA) {
    # Baseline R² should be identical across datasets (aligned samples)
    base_r2 <- era5_res$base_r2[i]
    gap <- 1 - base_r2

    pct_closed_era5[i]   <- (era5_res$weather_r2[i] - base_r2) / gap * 100
    pct_closed_narr[i]   <- (narr_res$weather_r2[i] - base_r2) / gap * 100
    pct_closed_merra2[i] <- (merra2_res$weather_r2[i] - base_r2) / gap * 100

    cat(sprintf("%-4d  %.4f      %.4f      %.4f      %.4f      %.1f%%         %.1f%%\n",
                i, base_r2, era5_res$weather_r2[i], narr_res$weather_r2[i],
                merra2_res$weather_r2[i], pct_closed_era5[i], pct_closed_narr[i]))
  }

  cat(sprintf("Avg:  %.4f      %.4f      %.4f      %.4f      %.1f%%         %.1f%%\n",
              mean(era5_res$base_r2), mean(era5_res$weather_r2),
              mean(narr_res$weather_r2), mean(merra2_res$weather_r2),
              mean(pct_closed_era5), mean(pct_closed_narr)))
  cat(sprintf("MERRA2 avg %% closed: %.1f%%\n\n", mean(pct_closed_merra2)))
}

# ============================================================
# Compare: fixed df=5 vs optimal splines
# ============================================================
cat("\n=== Fixed df=5 vs Optimal Splines: Does the ranking change? ===\n")

insample_fixed <- readRDS(file.path(OUT_DIR, "insample_results.RDS"))

for (reg in regions) {
  cat(sprintf("\n--- %s IC (Weather Model) ---\n", toupper(reg)))
  cat(sprintf("%-4s  %-20s  %-20s  %-10s\n",
              "BA", "Fixed (ERA5-NARR)", "Optimal (ERA5-NARR)", "Same sign?"))

  era5_opt <- results_opt[[paste(reg, "era5", sep = "_")]]$weather_r2
  narr_opt <- results_opt[[paste(reg, "narr", sep = "_")]]$weather_r2

  era5_fix <- insample_fixed[[paste(reg, "era5", sep = "_")]]$adjr2[, 2]
  narr_fix <- insample_fixed[[paste(reg, "narr", sep = "_")]]$adjr2[, 2]

  n_same <- 0
  for (i in 1:N_BA) {
    diff_fix <- era5_fix[i] - narr_fix[i]
    diff_opt <- era5_opt[i] - narr_opt[i]
    same <- sign(diff_fix) == sign(diff_opt)
    if (same) n_same <- n_same + 1
    cat(sprintf("%-4d  %+.5f             %+.5f             %s\n",
                i, diff_fix, diff_opt, ifelse(same, "YES", "**NO**")))
  }
  cat(sprintf("Agreement: %d/%d BAs\n", n_same, N_BA))
}

# ============================================================
# RMSE reduction metric
# ============================================================
cat("\n=== RMSE Reduction from Adding Weather (Optimal Splines) ===\n")

for (reg in regions) {
  cat(sprintf("\n--- %s IC ---\n", toupper(reg)))

  for (ds in datasets) {
    res <- results_opt[[paste(reg, ds, sep = "_")]]
    pct_reduction <- (res$base_rmse - res$weather_rmse) / res$base_rmse * 100
    cat(sprintf("  %-8s: avg RMSE reduction = %.1f%% (range: %.1f%% to %.1f%%)\n",
                ds, mean(pct_reduction), min(pct_reduction), max(pct_reduction)))
  }
}

# --- Save results ---
saveRDS(results_opt, file.path(OUT_DIR, "results_optimal_splines.RDS"))

# Export comparison table
comp_table <- data.frame()
for (reg in regions) {
  era5 <- results_opt[[paste(reg, "era5", sep = "_")]]
  narr <- results_opt[[paste(reg, "narr", sep = "_")]]
  merra2 <- results_opt[[paste(reg, "merra2", sep = "_")]]

  row <- data.frame(
    BA = 1:N_BA, region = reg,
    base_r2 = era5$base_r2,
    era5_weather = era5$weather_r2, narr_weather = narr$weather_r2, merra2_weather = merra2$weather_r2,
    era5_climate = era5$climate_r2, narr_climate = narr$climate_r2, merra2_climate = merra2$climate_r2,
    era5_rmse = era5$weather_rmse, narr_rmse = narr$weather_rmse, merra2_rmse = merra2$weather_rmse,
    pct_closed_era5 = (era5$weather_r2 - era5$base_r2) / (1 - era5$base_r2) * 100,
    pct_closed_narr = (narr$weather_r2 - narr$base_r2) / (1 - narr$base_r2) * 100,
    pct_closed_merra2 = (merra2$weather_r2 - merra2$base_r2) / (1 - merra2$base_r2) * 100
  )
  comp_table <- rbind(comp_table, row)
}
fwrite(comp_table, file.path(TABLE_DIR, "comparison_optimal_splines.csv"))

cat("\nOptimal spline comparison complete. Results saved.\n")
