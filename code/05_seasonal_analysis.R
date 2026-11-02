# 05_seasonal_analysis.R
# Seasonal decomposition: compare dataset performance by season
# Uses held-out (leave-one-year-out) predictions for fair comparison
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

cat("Running seasonal analysis (held-out predictions)...\n")

# Load aligned data (identical samples across all 3 datasets)
ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))

# --- Seasonal RMSE decomposition using held-out predictions ---
regions  <- c("east", "west")
datasets <- c("era5", "narr", "merra2")
seasons  <- c("Winter", "Spring", "Summer", "Fall")

seasonal_results <- list()

for (reg in regions) {
  for (ds in datasets) {
    cat(sprintf("  Seasonal RMSE (held-out): %s - %s\n", reg, ds))
    dt <- ALL_DATA[[reg]][[ds]]

    for (i in 1:N_BA) {
      ba_data <- dt[sf_id == i, ]
      s_res <- seasonal_r2(ba_data, WEATHER_FORMULA, years = YEARS)
      s_res$BA      <- i
      s_res$region  <- reg
      s_res$dataset <- ds
      seasonal_results[[paste(reg, ds, i, sep = "_")]] <- s_res
    }
  }
}

# ERCOT
for (ds in datasets) {
  cat(sprintf("  Seasonal RMSE (held-out): ercot - %s\n", ds))
  er_data <- ALL_DATA$ercot[[ds]]
  if (!"sf_id" %in% names(er_data)) er_data[, sf_id := 1]
  ba_data <- er_data[sf_id == 1, ]
  s_res <- seasonal_r2(ba_data, WEATHER_FORMULA, years = YEARS)
  s_res$BA      <- 1
  s_res$region  <- "ercot"
  s_res$dataset <- ds
  seasonal_results[[paste("ercot", ds, 1, sep = "_")]] <- s_res
}

# Combine all results
seasonal_df <- rbindlist(seasonal_results)
seasonal_df$dataset_label <- case_when(
  seasonal_df$dataset == "era5"   ~ "ERA5-Land",
  seasonal_df$dataset == "narr"   ~ "NARR",
  seasonal_df$dataset == "merra2" ~ "MERRA2"
)

# --- Summary tables ---
cat("\n=== Average Held-out RMSE by Season and Dataset ===\n")

summary_seasonal <- seasonal_df[, .(
  mean_rmse = mean(rmse)
), by = .(region, dataset_label, season)]

summary_wide <- dcast(summary_seasonal, region + season ~ dataset_label, value.var = "mean_rmse")
print(summary_wide)

# --- RMSE difference by season (ERA5 - NARR) ---
cat("\n=== ERA5 vs NARR Held-out RMSE Difference by Season ===\n")

era5_seasonal <- seasonal_df[dataset == "era5", .(BA, region, season, era5_rmse = rmse)]
narr_seasonal <- seasonal_df[dataset == "narr", .(BA, region, season, narr_rmse = rmse)]
merra2_seasonal <- seasonal_df[dataset == "merra2", .(BA, region, season, merra2_rmse = rmse)]

diff_seasonal <- merge(era5_seasonal, narr_seasonal, by = c("BA", "region", "season"))
diff_seasonal <- merge(diff_seasonal, merra2_seasonal, by = c("BA", "region", "season"))
diff_seasonal[, diff_era5_narr := era5_rmse - narr_rmse]
diff_seasonal[, diff_merra2_narr := merra2_rmse - narr_rmse]

# Negative diff = ERA5/MERRA2 has lower RMSE (better)
diff_summary <- diff_seasonal[, .(
  mean_diff_era5 = mean(diff_era5_narr),
  n_era5_better = sum(diff_era5_narr < 0),
  mean_diff_merra2 = mean(diff_merra2_narr),
  n_merra2_better = sum(diff_merra2_narr < 0),
  n_total = .N
), by = .(region, season)]

print(diff_summary)

# --- Save results ---
saveRDS(seasonal_df, file.path(OUT_DIR, "seasonal_results.RDS"))
fwrite(seasonal_df, file.path(TABLE_DIR, "seasonal_results.csv"))
fwrite(diff_summary, file.path(TABLE_DIR, "seasonal_diff_summary.csv"))

cat("\nSeasonal analysis complete. Results saved to output/\n")
