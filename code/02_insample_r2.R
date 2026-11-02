# 02_insample_r2.R
# Replicate original Chapter 3 in-sample R² comparison
# This validates that results match the original analysis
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

cat("Computing in-sample adjusted R² for all BAs and datasets...\n")

# Load aligned data (identical samples across all 3 datasets)
ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))

# --- Compute in-sample R2 for East, West, and ERCOT ---
regions <- c("east", "west")
datasets <- c("era5", "narr", "merra2")

results_list <- list()

for (reg in regions) {
  for (ds in datasets) {
    cat(sprintf("  Processing %s - %s...\n", reg, ds))
    res <- calc_insample_r2(ALL_DATA[[reg]][[ds]], n_ba = N_BA)
    results_list[[paste(reg, ds, sep = "_")]] <- res
  }
}

# ERCOT (single BA)
for (ds in datasets) {
  cat(sprintf("  Processing ercot - %s...\n", ds))
  er_data <- ALL_DATA$ercot[[ds]]
  # ERCOT may have sf_id = 1 or not; handle both cases
  if (!"sf_id" %in% names(er_data)) {
    er_data[, sf_id := 1]
  }
  res <- calc_insample_r2(er_data, n_ba = 1)
  results_list[[paste("ercot", ds, sep = "_")]] <- res
}

# --- Build comparison tables ---

# East Interconnect + ERCOT comparison table
build_comparison <- function(region, model_type = "Weather") {
  col_idx <- ifelse(model_type == "Weather", 2, 3)

  era5_r2   <- results_list[[paste(region, "era5", sep = "_")]]$adjr2[, col_idx]
  narr_r2   <- results_list[[paste(region, "narr", sep = "_")]]$adjr2[, col_idx]
  merra2_r2 <- results_list[[paste(region, "merra2", sep = "_")]]$adjr2[, col_idx]

  n <- length(era5_r2)
  comp <- data.table(
    BA       = 1:n,
    ERA5     = round(era5_r2, 4),
    NARR     = round(narr_r2, 4),
    MERRA2   = round(merra2_r2, 4),
    diff_ERA5_NARR   = round(era5_r2 - narr_r2, 5),
    diff_MERRA2_NARR = round(merra2_r2 - narr_r2, 5),
    best = ifelse(era5_r2 >= narr_r2 & era5_r2 >= merra2_r2, "ERA5-Land",
           ifelse(narr_r2 >= merra2_r2, "NARR", "MERRA2"))
  )
  return(comp)
}

# Build tables for all regions and models
for (reg in c("east", "west", "ercot")) {
  for (mod in c("Weather", "Climate")) {
    comp <- build_comparison(reg, mod)
    cat(sprintf("\n=== %s Interconnect - %s Model (In-Sample Adj. R²) ===\n",
                toupper(reg), mod))
    print(comp)

    # Save
    fname <- sprintf("insample_r2_%s_%s.csv", reg, tolower(mod))
    fwrite(comp, file.path(TABLE_DIR, fname))
  }
}

# --- Summary statistics ---
cat("\n=== Summary: Average R² across BAs ===\n")
cat(sprintf("%-20s %-10s %-10s %-10s\n", "Region/Model", "ERA5-Land", "NARR", "MERRA2"))
cat(paste(rep("-", 50), collapse = ""), "\n")

for (reg in c("east", "west")) {
  for (mod in c("Weather", "Climate")) {
    col_idx <- ifelse(mod == "Weather", 2, 3)
    era5_mean   <- mean(results_list[[paste(reg, "era5", sep="_")]]$adjr2[, col_idx])
    narr_mean   <- mean(results_list[[paste(reg, "narr", sep="_")]]$adjr2[, col_idx])
    merra2_mean <- mean(results_list[[paste(reg, "merra2", sep="_")]]$adjr2[, col_idx])
    cat(sprintf("%-20s %.4f     %.4f     %.4f\n",
                paste(reg, mod), era5_mean, narr_mean, merra2_mean))
  }
}

# Count how many BAs each dataset "wins"
cat("\n=== Number of BAs where each dataset has highest R² ===\n")
for (reg in c("east", "west")) {
  for (mod in c("Weather", "Climate")) {
    comp <- build_comparison(reg, mod)
    wins <- table(comp$best)
    cat(sprintf("  %s %s: %s\n", reg, mod,
                paste(names(wins), wins, sep="=", collapse=", ")))
  }
}

# Save full results
saveRDS(results_list, file.path(OUT_DIR, "insample_results.RDS"))
cat("\nIn-sample analysis complete. Results saved to output/\n")
