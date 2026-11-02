# 04b_dm_bandwidth_sensitivity.R
# DM test sensitivity to HAC bandwidth choice
# Reports BA-level test statistics and p-values for bw = 29, 72, 168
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

cat("Running DM bandwidth sensitivity analysis...\n")

# Load aligned data
ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))

# --- Parameterized DM test with explicit bandwidth ---
dm_test_bw <- function(resid1, resid2, max_lag) {
  d <- resid1^2 - resid2^2
  n <- length(d)
  d_bar <- mean(d)

  gamma_0 <- var(d) * (n - 1) / n
  gamma_sum <- 0
  for (j in 1:max_lag) {
    w_j <- 1 - j / (max_lag + 1)  # Bartlett kernel
    gamma_j <- sum((d[1:(n-j)] - d_bar) * (d[(1+j):n] - d_bar)) / n
    gamma_sum <- gamma_sum + 2 * w_j * gamma_j
  }
  var_d <- (gamma_0 + gamma_sum) / n

  if (var_d <= 0) {
    return(list(test_stat = NA, p_value = NA, mean_loss_diff = d_bar))
  }
  test_stat <- d_bar / sqrt(var_d)
  p_value <- 2 * pnorm(-abs(test_stat))
  return(list(test_stat = test_stat, p_value = p_value, mean_loss_diff = d_bar))
}

# --- Run DM tests at multiple bandwidths ---
bandwidths <- c(29, 72, 168)
regions <- c("east", "west")
results_all <- list()

for (reg in regions) {
  for (i in 1:N_BA) {
    era5_data <- ALL_DATA[[reg]][["era5"]][sf_id == i, ]
    narr_data <- ALL_DATA[[reg]][["narr"]][sf_id == i, ]

    # Compute held-out residuals (leave-one-year-out)
    resid_era5 <- numeric(0)
    resid_narr <- numeric(0)
    for (yr in YEARS) {
      fit_e <- lm(WEATHER_FORMULA, data = era5_data[year != yr, ])
      fit_n <- lm(WEATHER_FORMULA, data = narr_data[year != yr, ])
      pred_e <- predict(fit_e, era5_data[year == yr, ])
      pred_n <- predict(fit_n, narr_data[year == yr, ])
      resid_era5 <- c(resid_era5, log(era5_data[year == yr, ]$demand) - pred_e)
      resid_narr <- c(resid_narr, log(narr_data[year == yr, ]$demand) - pred_n)
    }

    for (bw in bandwidths) {
      dm <- dm_test_bw(resid_era5, resid_narr, max_lag = bw)
      results_all[[length(results_all) + 1]] <- data.frame(
        region = toupper(reg),
        BA = i,
        bandwidth = bw,
        test_stat = dm$test_stat,
        p_value = dm$p_value,
        loss_diff = dm$mean_loss_diff,
        stringsAsFactors = FALSE
      )
    }
    cat(sprintf("  %s BA%d complete\n", reg, i))
  }
}

results_df <- do.call(rbind, results_all)

# --- Summary table ---
summary_bw <- results_df %>%
  group_by(region, bandwidth) %>%
  summarize(
    ERA5_signif = sum(loss_diff < 0 & p_value < 0.05, na.rm = TRUE),
    NARR_signif = sum(loss_diff > 0 & p_value < 0.05, na.rm = TRUE),
    nonsignif   = sum(p_value >= 0.05, na.rm = TRUE),
    .groups = "drop"
  )

cat("\n=== Bandwidth Sensitivity Summary ===\n")
print(as.data.frame(summary_bw))

# --- Save ---
write.csv(results_df, file.path(TABLE_DIR, "dm_bandwidth_sensitivity_detail.csv"),
          row.names = FALSE)
write.csv(summary_bw, file.path(TABLE_DIR, "dm_bandwidth_sensitivity.csv"),
          row.names = FALSE)

cat("\nBandwidth sensitivity analysis complete.\n")
cat("BA-level detail saved to: dm_bandwidth_sensitivity_detail.csv\n")
cat("Summary saved to: dm_bandwidth_sensitivity.csv\n")
