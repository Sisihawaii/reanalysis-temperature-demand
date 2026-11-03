# 04_diebold_mariano.R
# Diebold-Mariano tests for statistical significance of forecast differences
# Tests whether held-out squared errors differ between datasets. The hourly loss
# differential is averaged within calendar weeks and the test uses a Newey-West
# variance of the weekly means (see dm_test in functions.R); 04b reports the
# hourly-HAC and daily-mean variants.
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

cat("Running Diebold-Mariano forecast comparison tests...\n")
cat("Comparing: ERA5 vs NARR, MERRA2 vs NARR, ERA5 vs MERRA2\n\n")

# Load aligned data (identical samples across all 3 datasets)
ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))

# --- DM tests for all BAs ---
# Comparisons (loss_diff = dataset1_sq_error - dataset2_sq_error):
#   1. ERA5 vs NARR (negative loss_diff = ERA5 better)
#   2. MERRA2 vs NARR (negative loss_diff = MERRA2 better)
#   3. ERA5 vs MERRA2 (negative loss_diff = ERA5 better)

comparisons <- list(
  c("era5", "narr"),
  c("merra2", "narr"),
  c("era5", "merra2")
)

regions <- c("east", "west")
models  <- list(weather = WEATHER_FORMULA, climate = CLIMATE_FORMULA)

dm_results <- list()

for (reg in regions) {
  for (mod_name in names(models)) {
    formula <- models[[mod_name]]

    for (comp in comparisons) {
      ds1 <- comp[1]
      ds2 <- comp[2]
      comp_label <- paste(ds1, "vs", ds2)
      cat(sprintf("  DM test: %s IC, %s model, %s\n", reg, mod_name, comp_label))

      dm_ba <- data.frame(
        BA = 1:N_BA,
        test_stat = NA_real_,
        p_value   = NA_real_,
        loss_diff = NA_real_,
        signif    = NA_character_,
        stringsAsFactors = FALSE
      )

      for (i in 1:N_BA) {
        ba_1 <- ALL_DATA[[reg]][[ds1]][sf_id == i, ]
        ba_2 <- ALL_DATA[[reg]][[ds2]][sf_id == i, ]

        dm <- dm_test_ba(ba_1, ba_2, formula, years = YEARS)

        dm_ba$test_stat[i] <- dm$test_stat
        dm_ba$p_value[i]   <- dm$p_value
        dm_ba$loss_diff[i] <- dm$mean_loss_diff

        # Significance stars
        if (!is.na(dm$p_value)) {
          dm_ba$signif[i] <- ifelse(dm$p_value < 0.01, "***",
                             ifelse(dm$p_value < 0.05, "**",
                             ifelse(dm$p_value < 0.10, "*", "")))
        }
      }

      key <- paste(reg, mod_name, ds1, "vs", ds2, sep = "_")
      dm_results[[key]] <- dm_ba
    }
  }
}

# ERCOT DM tests
for (mod_name in names(models)) {
  formula <- models[[mod_name]]
  for (comp in comparisons) {
    ds1 <- comp[1]
    ds2 <- comp[2]
    comp_label <- paste(ds1, "vs", ds2)
    cat(sprintf("  DM test: ERCOT, %s model, %s\n", mod_name, comp_label))

    er_1 <- ALL_DATA$ercot[[ds1]]
    er_2 <- ALL_DATA$ercot[[ds2]]
    if (!"sf_id" %in% names(er_1)) er_1[, sf_id := 1]
    if (!"sf_id" %in% names(er_2)) er_2[, sf_id := 1]

    ba_1 <- er_1[sf_id == 1, ]
    ba_2 <- er_2[sf_id == 1, ]
    dm <- dm_test_ba(ba_1, ba_2, formula, years = YEARS)

    key <- paste("ercot", mod_name, ds1, "vs", ds2, sep = "_")
    dm_results[[key]] <- data.frame(
      BA = 1, test_stat = dm$test_stat,
      p_value = dm$p_value, loss_diff = dm$mean_loss_diff,
      signif = ifelse(!is.na(dm$p_value) && dm$p_value < 0.01, "***",
               ifelse(!is.na(dm$p_value) && dm$p_value < 0.05, "**",
               ifelse(!is.na(dm$p_value) && dm$p_value < 0.10, "*", "")))
    )
  }
}

# --- Print summary ---
cat("\n=== Diebold-Mariano Test Results Summary ===\n")
cat("Negative loss_diff = first dataset has LOWER squared errors (better)\n")
cat("Negative test_stat = first dataset is significantly better\n\n")

# Summary table: ERA5 vs NARR
cat("--- ERA5-Land vs NARR (Weather Model) ---\n")
for (reg in c("east", "west", "ercot")) {
  key <- paste(reg, "weather_era5_vs_narr", sep = "_")
  dm <- dm_results[[key]]
  n_signif <- sum(dm$p_value < 0.05, na.rm = TRUE)
  n_era5_better <- sum(dm$loss_diff < 0, na.rm = TRUE)
  cat(sprintf("  %s: %d/%d BAs ERA5 better, %d significantly (p<0.05)\n",
              toupper(reg), n_era5_better, nrow(dm), n_signif))
}

cat("\n--- MERRA2 vs NARR (Weather Model) ---\n")
for (reg in c("east", "west", "ercot")) {
  key <- paste(reg, "weather_merra2_vs_narr", sep = "_")
  dm <- dm_results[[key]]
  n_signif <- sum(dm$p_value < 0.05, na.rm = TRUE)
  n_merra2_better <- sum(dm$loss_diff < 0, na.rm = TRUE)
  cat(sprintf("  %s: %d/%d BAs MERRA2 better, %d significantly (p<0.05)\n",
              toupper(reg), n_merra2_better, nrow(dm), n_signif))
}

cat("\n--- ERA5-Land vs MERRA2 (Weather Model) ---\n")
for (reg in c("east", "west", "ercot")) {
  key <- paste(reg, "weather_era5_vs_merra2", sep = "_")
  dm <- dm_results[[key]]
  n_signif <- sum(dm$p_value < 0.05, na.rm = TRUE)
  n_era5_better <- sum(dm$loss_diff < 0, na.rm = TRUE)
  cat(sprintf("  %s: %d/%d BAs ERA5 better, %d significantly (p<0.05)\n",
              toupper(reg), n_era5_better, nrow(dm), n_signif))
}

# --- Save detailed results ---
saveRDS(dm_results, file.path(OUT_DIR, "dm_results.RDS"))

# Export a combined CSV for the paper
dm_summary <- data.frame()
for (key in names(dm_results)) {
  dm_df <- dm_results[[key]]
  parts <- strsplit(key, "_")[[1]]
  dm_df$region <- parts[1]
  dm_df$model  <- parts[2]
  dm_df$comparison <- paste(parts[3:length(parts)], collapse = "_")
  dm_summary <- rbind(dm_summary, dm_df)
}
fwrite(dm_summary, file.path(TABLE_DIR, "dm_tests_all.csv"))

# --- Benjamini-Hochberg correction for ERA5 vs NARR weather-model tests ---
cat("\n=== Benjamini-Hochberg Correction (ERA5 vs NARR, Weather Model) ===\n")
bh_pvals <- c()
bh_labels <- c()
for (reg in c("east", "west", "ercot")) {
  key <- paste(reg, "weather_era5_vs_narr", sep = "_")
  dm <- dm_results[[key]]
  bh_pvals <- c(bh_pvals, dm$p_value)
  bh_labels <- c(bh_labels, paste0(toupper(reg), "_BA", dm$BA))
}
bh_adj <- p.adjust(bh_pvals, method = "BH")
cat(sprintf("  Total tests: %d\n", length(bh_pvals)))
cat(sprintf("  Nominally significant (p<0.05): %d\n", sum(bh_pvals < 0.05, na.rm = TRUE)))
cat(sprintf("  BH-adjusted significant (q<0.05): %d\n", sum(bh_adj < 0.05, na.rm = TRUE)))

bh_df <- data.frame(label = bh_labels, p_value = bh_pvals, p_adj_bh = bh_adj)
write.csv(bh_df, file.path(TABLE_DIR, "dm_bh_correction.csv"), row.names = FALSE)
cat("  BH results saved to dm_bh_correction.csv\n")

cat("\nDiebold-Mariano tests complete. Results saved to output/\n")
