# 03_cross_validation.R
# Out-of-sample (leave-one-year-out) cross-validation for ALL BAs
# The original analysis only did CV for BA1; this extends to all 31 BAs
# Prerequisites: Run 01_load_data.R first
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

cat("Running leave-one-year-out cross-validation for all BAs...\n")
cat("This may take several minutes.\n\n")

# Load aligned data (identical samples across all 3 datasets)
ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))

# --- Cross-validation for East and West interconnects ---
regions  <- c("east", "west")
datasets <- c("era5", "narr", "merra2")

cv_results <- list()

for (reg in regions) {
  for (ds in datasets) {
    cat(sprintf("  CV: %s - %s (15 BAs x 3 folds)...\n", reg, ds))
    cv_res <- cv_r2_all_bas(ALL_DATA[[reg]][[ds]], n_ba = N_BA, years = YEARS)
    cv_res$region  <- reg
    cv_res$dataset <- ds
    cv_results[[paste(reg, ds, sep = "_")]] <- cv_res
  }
}

# ERCOT
for (ds in datasets) {
  cat(sprintf("  CV: ercot - %s (1 BA x 3 folds)...\n", ds))
  er_data <- ALL_DATA$ercot[[ds]]
  if (!"sf_id" %in% names(er_data)) {
    er_data[, sf_id := 1]
  }
  cv_res <- cv_r2_all_bas(er_data, n_ba = 1, years = YEARS)
  cv_res$region  <- "ercot"
  cv_res$dataset <- ds
  cv_results[[paste("ercot", ds, sep = "_")]] <- cv_res
}

# --- Build out-of-sample comparison tables ---
cat("\n=== Out-of-Sample R² Comparison (Weather Model) ===\n")

build_cv_comparison <- function(region, model = "weather") {
  col <- paste0(model, "_test_R2")

  era5_r2   <- cv_results[[paste(region, "era5", sep = "_")]][[col]]
  narr_r2   <- cv_results[[paste(region, "narr", sep = "_")]][[col]]
  merra2_r2 <- cv_results[[paste(region, "merra2", sep = "_")]][[col]]

  comp <- data.table(
    BA = seq_along(era5_r2),
    ERA5_oos_R2   = round(era5_r2, 4),
    NARR_oos_R2   = round(narr_r2, 4),
    MERRA2_oos_R2 = round(merra2_r2, 4),
    diff_ERA5_NARR   = round(era5_r2 - narr_r2, 5),
    diff_MERRA2_NARR = round(merra2_r2 - narr_r2, 5),
    best = ifelse(era5_r2 >= narr_r2 & era5_r2 >= merra2_r2, "ERA5-Land",
           ifelse(narr_r2 >= merra2_r2, "NARR", "MERRA2"))
  )
  return(comp)
}

for (reg in c("east", "west", "ercot")) {
  for (mod in c("weather", "climate")) {
    comp <- build_cv_comparison(reg, mod)
    cat(sprintf("\n--- %s IC, %s model (OOS R²) ---\n", toupper(reg), mod))
    print(comp)
    fname <- sprintf("cv_r2_%s_%s.csv", reg, mod)
    fwrite(comp, file.path(TABLE_DIR, fname))
  }
}

# --- Summary: Average OOS R² ---
cat("\n=== Summary: Average Out-of-Sample R² ===\n")
cat(sprintf("%-25s %-12s %-12s %-12s\n", "Region/Model", "ERA5-Land", "NARR", "MERRA2"))
cat(paste(rep("-", 61), collapse = ""), "\n")

for (reg in c("east", "west", "ercot")) {
  for (mod in c("weather", "climate")) {
    col <- paste0(mod, "_test_R2")
    era5_mean   <- mean(cv_results[[paste(reg, "era5", sep="_")]][[col]])
    narr_mean   <- mean(cv_results[[paste(reg, "narr", sep="_")]][[col]])
    merra2_mean <- mean(cv_results[[paste(reg, "merra2", sep="_")]][[col]])
    cat(sprintf("%-25s %.4f       %.4f       %.4f\n",
                paste(reg, mod), era5_mean, narr_mean, merra2_mean))
  }
}

# --- Compare in-sample vs out-of-sample ---
cat("\n=== In-Sample vs Out-of-Sample R² (Weather Model, East IC average) ===\n")
insample <- readRDS(file.path(OUT_DIR, "insample_results.RDS"))
for (ds in datasets) {
  is_mean <- mean(insample[[paste("east", ds, sep="_")]]$adjr2[, 2])  # Weather col
  oos_mean <- mean(cv_results[[paste("east", ds, sep="_")]]$weather_test_R2)
  cat(sprintf("  %-10s In-sample: %.4f  OOS: %.4f  Gap: %.4f\n",
              ds, is_mean, oos_mean, is_mean - oos_mean))
}

# --- Held-out numbers quoted in the paper (Weather Model) ---
cat("\n=== Held-out Weather Model: numbers quoted in the paper ===\n")
n_best <- 0
for (reg in c("east", "west", "ercot")) {
  r <- setNames(lapply(datasets, function(ds) cv_results[[paste(reg, ds, sep = "_")]]), datasets)
  rmse <- sapply(r, function(x) mean(x$weather_test_RMSE))
  best <- sum(r$era5$weather_test_R2 >= pmax(r$narr$weather_test_R2, r$merra2$weather_test_R2))
  n_best <- n_best + best
  cat(sprintf("  %-5s ERA5-Land RMSE %+.2f%% relative to NARR (%.4f log points lower); ERA5-Land best in %d of %d BAs\n",
              toupper(reg), 100 * (rmse[["era5"]] / rmse[["narr"]] - 1), rmse[["narr"]] - rmse[["era5"]],
              best, nrow(r$era5)))
}
cat(sprintf("  ERA5-Land has the highest held-out R2 in %d of 31 BAs\n", n_best))
east_gap <- mean(cv_results$east_narr$weather_test_RMSE) - mean(cv_results$east_era5$weather_test_RMSE)
east_mw  <- mean(ALL_DATA$east$era5$demand)
cat(sprintf("  East: mean hourly demand per BA %.0f MW; the RMSE gap of %.4f log points is about %.0f MWh per BA-hour\n",
            east_mw, east_gap, east_gap * east_mw))

# Save CV results
saveRDS(cv_results, file.path(OUT_DIR, "cv_results.RDS"))

# Also save a combined long-format table for easy plotting
cv_long <- rbindlist(cv_results)
fwrite(cv_long, file.path(TABLE_DIR, "cv_results_all.csv"))

cat("\nCross-validation complete. Results saved to output/\n")
