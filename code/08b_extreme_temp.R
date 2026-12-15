# 08b_extreme_temp.R
# Extreme temperature analysis: does ERA5's advantage grow during
# heat waves and cold snaps?
# Grid operators care most about demand forecasting during extremes.
#
# Uses ERA5 temperature as the common reference for defining
# temperature regimes across all datasets, so all products are
# evaluated on the same set of hours. Uses held-out (leave-one-year-out)
# predictions rather than fitted residuals.
#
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

cat("Running extreme temperature analysis (common reference, held-out)...\n")

ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))

# Define temperature thresholds
HEAT_THRESHOLD <- 30  # degrees C
COLD_THRESHOLD <- 0   # degrees C

regions  <- c("east", "west")
datasets <- c("era5", "narr", "merra2")

# ============================================================
# 1. RMSE by temperature regime using held-out predictions
#    ERA5 temperature defines regimes for ALL datasets
# ============================================================
cat("\n=== RMSE by Temperature Regime (held-out, common ERA5 reference) ===\n")

regime_results <- list()

for (reg in regions) {
  # Get ERA5 temperature as common reference for regime classification
  era5_dt <- ALL_DATA[[reg]][["era5"]]

  for (i in 1:N_BA) {
    # ERA5 reference temperature for this BA
    era5_ba <- era5_dt[sf_id == i, ]
    ref_temp <- era5_ba$temp  # common reference

    # Define regime indices once using ERA5 temperature
    cold_idx <- ref_temp < COLD_THRESHOLD
    mild_idx <- ref_temp >= COLD_THRESHOLD & ref_temp <= HEAT_THRESHOLD
    hot_idx  <- ref_temp > HEAT_THRESHOLD

    for (ds in datasets) {
      dt <- ALL_DATA[[reg]][[ds]]
      ba_data <- dt[sf_id == i, ]

      # Held-out predictions via leave-one-year-out CV
      held_out_resid <- rep(NA_real_, nrow(ba_data))
      for (yr in YEARS) {
        train_idx <- ba_data$year != yr
        test_idx  <- ba_data$year == yr
        fit <- lm(WEATHER_FORMULA, data = ba_data[train_idx, ])
        pred <- predict(fit, ba_data[test_idx, ])
        held_out_resid[test_idx] <- log(ba_data[test_idx, ]$demand) - pred
      }

      regime_results[[paste(reg, ds, i, sep = "_")]] <- data.frame(
        BA = i, region = reg, dataset = ds,
        n_cold = sum(cold_idx),
        n_mild = sum(mild_idx),
        n_hot  = sum(hot_idx),
        rmse_cold = if (sum(cold_idx) > 10) sqrt(mean(held_out_resid[cold_idx]^2)) else NA,
        rmse_mild = sqrt(mean(held_out_resid[mild_idx]^2)),
        rmse_hot  = if (sum(hot_idx) > 10) sqrt(mean(held_out_resid[hot_idx]^2)) else NA,
        rmse_all  = sqrt(mean(held_out_resid^2)),
        stringsAsFactors = FALSE
      )
    }
  }
}

regime_df <- rbindlist(regime_results)

# Verify sample counts are identical across datasets for each BA/region
cat("\n--- Sample count check (should be identical across datasets) ---\n")
count_check <- regime_df[, .(n_cold = unique(n_cold), n_mild = unique(n_mild),
                              n_hot = unique(n_hot)), by = .(region, BA)]
cat(sprintf("  All BAs have consistent regime counts: %s\n",
            nrow(count_check) == N_BA * length(regions)))

# Summary by region and dataset
cat("\n--- Average RMSE by temperature regime (held-out) ---\n")
regime_summary <- regime_df[, .(
  RMSE_cold = mean(rmse_cold, na.rm = TRUE),
  RMSE_mild = mean(rmse_mild, na.rm = TRUE),
  RMSE_hot  = mean(rmse_hot, na.rm = TRUE),
  RMSE_all  = mean(rmse_all)
), by = .(region, dataset)]
regime_summary$dataset <- factor(regime_summary$dataset, levels = c("era5", "narr", "merra2"))
regime_summary <- regime_summary[order(region, dataset)]
print(regime_summary)

# ============================================================
# 2. ERA5 advantage by regime
# ============================================================
cat("\n=== ERA5 Advantage by Temperature Regime (held-out) ===\n")

for (reg in regions) {
  cat(sprintf("\n--- %s IC ---\n", toupper(reg)))

  era5_df <- regime_df[region == reg & dataset == "era5", ]
  narr_df <- regime_df[region == reg & dataset == "narr", ]
  merra2_df <- regime_df[region == reg & dataset == "merra2", ]

  # ERA5 vs NARR RMSE difference (negative = ERA5 better)
  diff_cold <- mean(era5_df$rmse_cold - narr_df$rmse_cold, na.rm = TRUE)
  diff_mild <- mean(era5_df$rmse_mild - narr_df$rmse_mild, na.rm = TRUE)
  diff_hot  <- mean(era5_df$rmse_hot - narr_df$rmse_hot, na.rm = TRUE)
  diff_all  <- mean(era5_df$rmse_all - narr_df$rmse_all)

  cat(sprintf("  ERA5 vs NARR (neg = ERA5 better):\n"))
  cat(sprintf("    Cold (<0C):  %.5f\n", diff_cold))
  cat(sprintf("    Mild (0-30): %.5f\n", diff_mild))
  cat(sprintf("    Hot (>30C):  %.5f\n", diff_hot))
  cat(sprintf("    All:         %.5f\n", diff_all))

  # ERA5 vs MERRA2
  diff_cold_m <- mean(era5_df$rmse_cold - merra2_df$rmse_cold, na.rm = TRUE)
  diff_mild_m <- mean(era5_df$rmse_mild - merra2_df$rmse_mild, na.rm = TRUE)
  diff_hot_m  <- mean(era5_df$rmse_hot - merra2_df$rmse_hot, na.rm = TRUE)
  diff_all_m  <- mean(era5_df$rmse_all - merra2_df$rmse_all)

  cat(sprintf("  ERA5 vs MERRA2 (neg = ERA5 better):\n"))
  cat(sprintf("    Cold (<0C):  %.5f\n", diff_cold_m))
  cat(sprintf("    Mild (0-30): %.5f\n", diff_mild_m))
  cat(sprintf("    Hot (>30C):  %.5f\n", diff_hot_m))
  cat(sprintf("    All:         %.5f\n", diff_all_m))

  # Count BAs where ERA5 is better in each regime
  n_era5_cold <- sum(era5_df$rmse_cold < narr_df$rmse_cold, na.rm = TRUE)
  n_era5_mild <- sum(era5_df$rmse_mild < narr_df$rmse_mild)
  n_era5_hot  <- sum(era5_df$rmse_hot < narr_df$rmse_hot, na.rm = TRUE)
  n_valid_cold <- sum(!is.na(era5_df$rmse_cold) & !is.na(narr_df$rmse_cold))
  n_valid_hot  <- sum(!is.na(era5_df$rmse_hot) & !is.na(narr_df$rmse_hot))

  cat(sprintf("  BAs where ERA5 beats NARR: cold %d/%d, mild %d/%d, hot %d/%d\n",
              n_era5_cold, n_valid_cold, n_era5_mild, N_BA, n_era5_hot, n_valid_hot))
}

# ============================================================
# 2b. Sensitivity to the reference temperature that defines the regimes:
#     each product's own temperature and the three-product mean
# ============================================================
cat("\n=== Regime results by reference temperature (held-out) ===\n")

ref_results <- list()
for (reg in regions) {
  for (i in 1:N_BA) {
    ba  <- lapply(setNames(datasets, datasets), function(ds) ALL_DATA[[reg]][[ds]][sf_id == i])
    res <- lapply(ba, function(d) heldout_resid(d, WEATHER_FORMULA, YEARS)$resid)   # same row order as ba
    refs <- list(era5 = ba$era5$temp, narr = ba$narr$temp, merra2 = ba$merra2$temp,
                 mean3 = (ba$era5$temp + ba$narr$temp + ba$merra2$temp) / 3)
    for (rf in names(refs)) {
      idx <- list(cold = refs[[rf]] < COLD_THRESHOLD,
                  mild = refs[[rf]] >= COLD_THRESHOLD & refs[[rf]] <= HEAT_THRESHOLD,
                  hot  = refs[[rf]] > HEAT_THRESHOLD)
      for (rg in names(idx)) {
        n <- sum(idx[[rg]])
        rmse <- sapply(res, function(r) if (n > 10) sqrt(mean(r[idx[[rg]]]^2)) else NA_real_)
        ref_results[[length(ref_results) + 1]] <- data.table(
          region = reg, BA = i, reference = rf, regime = rg, n_hours = n,
          era5_minus_narr = rmse[["era5"]] - rmse[["narr"]],
          era5_minus_merra2 = rmse[["era5"]] - rmse[["merra2"]])
      }
    }
  }
}
ref_df <- rbindlist(ref_results)
ref_summary <- ref_df[, .(n_ba = sum(!is.na(era5_minus_narr)),
                          ERA5_minus_NARR = mean(era5_minus_narr, na.rm = TRUE),
                          ERA5_minus_MERRA2 = mean(era5_minus_merra2, na.rm = TRUE)),
                      by = .(region, reference, regime)]
print(ref_summary, digits = 3)
fwrite(ref_summary, file.path(TABLE_DIR, "extreme_temp_reference_sensitivity.csv"))

# ============================================================
# 3. Extreme quantile analysis (top/bottom 5% of ERA5 temperatures)
# ============================================================
cat("\n=== Extreme Quantile Analysis (top/bottom 5%, ERA5 reference) ===\n")

quantile_results <- list()

for (reg in regions) {
  era5_dt <- ALL_DATA[[reg]][["era5"]]

  for (i in 1:N_BA) {
    era5_ba <- era5_dt[sf_id == i, ]
    ref_temp <- era5_ba$temp

    q05 <- quantile(ref_temp, 0.05)
    q95 <- quantile(ref_temp, 0.95)

    bottom5 <- ref_temp <= q05
    top5    <- ref_temp >= q95
    middle  <- !bottom5 & !top5

    for (ds in datasets) {
      dt <- ALL_DATA[[reg]][[ds]]
      ba_data <- dt[sf_id == i, ]

      # Held-out predictions
      held_out_resid <- rep(NA_real_, nrow(ba_data))
      for (yr in YEARS) {
        train_idx <- ba_data$year != yr
        test_idx  <- ba_data$year == yr
        fit <- lm(WEATHER_FORMULA, data = ba_data[train_idx, ])
        pred <- predict(fit, ba_data[test_idx, ])
        held_out_resid[test_idx] <- log(ba_data[test_idx, ]$demand) - pred
      }

      quantile_results[[paste(reg, ds, i, sep = "_")]] <- data.frame(
        BA = i, region = reg, dataset = ds,
        q05 = q05, q95 = q95,
        rmse_bottom5 = sqrt(mean(held_out_resid[bottom5]^2)),
        rmse_middle  = sqrt(mean(held_out_resid[middle]^2)),
        rmse_top5    = sqrt(mean(held_out_resid[top5]^2)),
        stringsAsFactors = FALSE
      )
    }
  }
}

quantile_df <- rbindlist(quantile_results)

cat("\n--- Average RMSE by temperature quantile (held-out) ---\n")
q_summary <- quantile_df[, .(
  RMSE_bottom5 = mean(rmse_bottom5),
  RMSE_middle  = mean(rmse_middle),
  RMSE_top5    = mean(rmse_top5)
), by = .(region, dataset)]
q_summary$dataset <- factor(q_summary$dataset, levels = c("era5", "narr", "merra2"))
q_summary <- q_summary[order(region, dataset)]
print(q_summary)

# ERA5 advantage at extremes
cat("\n--- ERA5 vs NARR RMSE difference at extremes (held-out) ---\n")
for (reg in regions) {
  era5_q <- quantile_df[region == reg & dataset == "era5", ]
  narr_q <- quantile_df[region == reg & dataset == "narr", ]

  cat(sprintf("  %s: bottom 5%% = %.5f, middle = %.5f, top 5%% = %.5f\n",
              toupper(reg),
              mean(era5_q$rmse_bottom5 - narr_q$rmse_bottom5),
              mean(era5_q$rmse_middle - narr_q$rmse_middle),
              mean(era5_q$rmse_top5 - narr_q$rmse_top5)))
}

# ============================================================
# 4. Figure: RMSE by temperature regime
# ============================================================
cat("\nGenerating extreme temperature figure...\n")

if (!requireNamespace("patchwork", quietly = TRUE)) install.packages("patchwork")
library(patchwork)

# Reshape for plotting
regime_plot <- regime_df[, .(BA, region, dataset,
                             Cold = rmse_cold, Mild = rmse_mild, Hot = rmse_hot)]
regime_long <- melt(regime_plot, id.vars = c("BA", "region", "dataset"),
                    variable.name = "regime", value.name = "rmse")
regime_long <- regime_long[!is.na(rmse)]
regime_long$dataset_label <- case_when(
  regime_long$dataset == "era5" ~ "ERA5-Land",
  regime_long$dataset == "narr" ~ "NARR",
  regime_long$dataset == "merra2" ~ "MERRA2"
)

# Average across BAs
regime_avg <- regime_long[, .(mean_rmse = mean(rmse)), by = .(region, dataset_label, regime)]
regime_avg$regime <- factor(regime_avg$regime, levels = c("Cold", "Mild", "Hot"))

fig_extreme <- ggplot(regime_avg,
                      aes(x = regime, y = mean_rmse, fill = dataset_label)) +
  geom_bar(stat = "identity", position = "dodge", alpha = 0.8, width = 0.7) +
  facet_wrap(~toupper(region)) +
  scale_fill_manual(values = COLORS) +
  labs(x = "Temperature Regime (defined by ERA5-Land temperature)",
       y = "Average out-of-sample RMSE (log demand)",
       fill = "Dataset") +
  THEME_PUB +
  theme(legend.position = "bottom")

save_fig(file.path(FIG_DIR, "fig_extreme_temp_rmse.pdf"), fig_extreme,
       width = 9, height = 5, units = "in")
cat("  Saved fig_extreme_temp_rmse.pdf\n")

# ============================================================
# Save results
# ============================================================
extreme_results <- list(
  regime = regime_df,
  quantile = quantile_df
)
saveRDS(extreme_results, file.path(OUT_DIR, "extreme_temp_results.RDS"))
fwrite(regime_df, file.path(TABLE_DIR, "extreme_temp_regime.csv"))
fwrite(quantile_df, file.path(TABLE_DIR, "extreme_temp_quantile.csv"))

# ============================================================
# 5. Minimum-hours threshold sensitivity
# ============================================================
cat("\n=== Minimum-Hours Threshold Sensitivity ===\n")

thresholds <- c(10, 100, 200)
sens_results <- list()

for (thr in thresholds) {
  for (reg in regions) {
    era5_r <- regime_df[region == reg & dataset == "era5"]
    narr_r <- regime_df[region == reg & dataset == "narr"]

    # Cold regime: include BA only if n_cold > thr
    cold_mask <- era5_r$n_cold > thr
    hot_mask  <- era5_r$n_hot > thr

    diff_cold <- if (sum(cold_mask) > 0)
      mean(era5_r$rmse_cold[cold_mask] - narr_r$rmse_cold[cold_mask], na.rm = TRUE) else NA
    diff_mild <- mean(era5_r$rmse_mild - narr_r$rmse_mild, na.rm = TRUE)
    diff_hot  <- if (sum(hot_mask) > 0)
      mean(era5_r$rmse_hot[hot_mask] - narr_r$rmse_hot[hot_mask], na.rm = TRUE) else NA

    sens_results[[paste(reg, thr)]] <- data.frame(
      region = reg, min_hours = thr,
      n_cold_BAs = sum(cold_mask), n_hot_BAs = sum(hot_mask),
      ERA5_minus_NARR_cold = diff_cold,
      ERA5_minus_NARR_mild = diff_mild,
      ERA5_minus_NARR_hot  = diff_hot,
      stringsAsFactors = FALSE
    )
  }
}

sens_df <- rbindlist(sens_results)
cat("\n")
print(sens_df)

fwrite(sens_df, file.path(TABLE_DIR, "extreme_temp_threshold_sensitivity.csv"))
cat(sprintf("\nSaved threshold sensitivity to %s\n",
            file.path(TABLE_DIR, "extreme_temp_threshold_sensitivity.csv")))

cat("\nExtreme temperature analysis complete. Results saved.\n")
