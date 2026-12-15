# 06_summary_tables.R
# Generate LaTeX-formatted summary tables for publication
# Prerequisites: Run 02-05 first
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

# Load xtable for LaTeX output
if (!requireNamespace("xtable", quietly = TRUE)) {
  install.packages("xtable")
}
library(xtable)

cat("Generating publication-ready tables...\n")

# --- Table 1: Dataset characteristics ---
cat("\n=== Table 1: Reanalysis Dataset Characteristics ===\n")

tbl1 <- data.frame(
  Dataset = c("ERA5-Land", "NARR", "MERRA2"),
  Source  = c("ECMWF", "NCEP/NOAA", "NASA GMAO"),
  `Spatial Res.` = c("9 km", "32 km", "50 km"),
  `Temporal Res.` = c("1 hour", "3 hours (interpolated)", "1 hour"),
  Coverage = c("1950--present", "1979--present", "1980--present"),
  `Variable Used` = c("2m temperature", "air.2m", "T2M"),
  check.names = FALSE
)

print(xtable(tbl1, caption = "Characteristics of the three reanalysis datasets compared.",
             label = "tab:datasets"),
      include.rownames = FALSE,
      file = file.path(TABLE_DIR, "table1_datasets.tex"))

# --- Table 2: In-sample R² comparison (all BAs) ---
cat("\n=== Table 2: In-Sample Adjusted R² ===\n")

insample <- readRDS(file.path(OUT_DIR, "insample_results.RDS"))

# Build the in-sample R² tables for the East and West ICs
build_r2_table <- function(region, model_col) {
  era5_r2   <- insample[[paste(region, "era5", sep="_")]]$adjr2[, model_col]
  narr_r2   <- insample[[paste(region, "narr", sep="_")]]$adjr2[, model_col]
  merra2_r2 <- insample[[paste(region, "merra2", sep="_")]]$adjr2[, model_col]

  tbl <- data.frame(
    BA = 1:length(era5_r2),
    `ERA5-Land` = round(era5_r2, 4),
    NARR = round(narr_r2, 4),
    MERRA2 = round(merra2_r2, 4),
    `ERA5-NARR` = round(era5_r2 - narr_r2, 4),
    `MERRA2-NARR` = round(merra2_r2 - narr_r2, 4),
    check.names = FALSE
  )

  # Add average row
  avg_row <- data.frame(
    BA = NA,
    `ERA5-Land` = round(mean(era5_r2), 4),
    NARR = round(mean(narr_r2), 4),
    MERRA2 = round(mean(merra2_r2), 4),
    `ERA5-NARR` = round(mean(era5_r2 - narr_r2), 4),
    `MERRA2-NARR` = round(mean(merra2_r2 - narr_r2), 4),
    check.names = FALSE
  )
  avg_row$BA <- "Avg"

  tbl$BA <- as.character(tbl$BA)
  tbl <- rbind(tbl, avg_row)
  return(tbl)
}

# East IC - Weather Model
tbl2_east_w <- build_r2_table("east", 2)
print(xtable(tbl2_east_w,
             caption = "In-sample adjusted $R^2$ for the Weather Model, Eastern Interconnect.",
             label = "tab:r2_east_weather", digits = 4),
      include.rownames = FALSE,
      file = file.path(TABLE_DIR, "table2_r2_east_weather.tex"))

# West IC - Weather Model
tbl2_west_w <- build_r2_table("west", 2)
print(xtable(tbl2_west_w,
             caption = "In-sample adjusted $R^2$ for the Weather Model, West Interconnect.",
             label = "tab:r2_west_weather", digits = 4),
      include.rownames = FALSE,
      file = file.path(TABLE_DIR, "table2_r2_west_weather.tex"))

# East IC - Climate Model
tbl2_east_c <- build_r2_table("east", 3)
print(xtable(tbl2_east_c,
             caption = "In-sample adjusted $R^2$ for the Climate Model, Eastern Interconnect.",
             label = "tab:r2_east_climate", digits = 4),
      include.rownames = FALSE,
      file = file.path(TABLE_DIR, "table2_r2_east_climate.tex"))

# West IC - Climate Model
tbl2_west_c <- build_r2_table("west", 3)
print(xtable(tbl2_west_c,
             caption = "In-sample adjusted $R^2$ for the Climate Model, West Interconnect.",
             label = "tab:r2_west_climate", digits = 4),
      include.rownames = FALSE,
      file = file.path(TABLE_DIR, "table2_r2_west_climate.tex"))

# --- Table 3: DM test summary ---
cat("\n=== Table 3: Diebold-Mariano Test Summary ===\n")

if (file.exists(file.path(OUT_DIR, "dm_results.RDS"))) {
  dm_results <- readRDS(file.path(OUT_DIR, "dm_results.RDS"))

  # Summary: ERA5 vs NARR and MERRA2 vs NARR for each region
  # Report directional wins separately with consistent column names
  dm_summary_rows <- list()
  for (reg in c("east", "west")) {
    for (mod in c("weather", "climate")) {
      key <- paste(reg, mod, "era5_vs_narr", sep = "_")
      if (!is.null(dm_results[[key]])) {
        dm <- dm_results[[key]]
        dm_summary_rows[[length(dm_summary_rows) + 1]] <- data.frame(
          Region = toupper(reg),
          Model = tools::toTitleCase(mod),
          Comparison = "ERA5 vs NARR",
          Ds1_better = sum(dm$loss_diff < 0, na.rm = TRUE),
          Ds1_signif = sum(dm$loss_diff < 0 & dm$p_value < 0.05, na.rm = TRUE),
          Ds2_signif = sum(dm$loss_diff > 0 & dm$p_value < 0.05, na.rm = TRUE),
          Nonsignif  = sum(dm$p_value >= 0.05, na.rm = TRUE),
          stringsAsFactors = FALSE
        )
      }

      key2 <- paste(reg, mod, "merra2_vs_narr", sep = "_")
      if (!is.null(dm_results[[key2]])) {
        dm2 <- dm_results[[key2]]
        dm_summary_rows[[length(dm_summary_rows) + 1]] <- data.frame(
          Region = toupper(reg),
          Model = tools::toTitleCase(mod),
          Comparison = "NARR vs MERRA2",
          Ds1_better = sum(dm2$loss_diff > 0, na.rm = TRUE),
          Ds1_signif = sum(dm2$loss_diff > 0 & dm2$p_value < 0.05, na.rm = TRUE),
          Ds2_signif = sum(dm2$loss_diff < 0 & dm2$p_value < 0.05, na.rm = TRUE),
          Nonsignif  = sum(dm2$p_value >= 0.05, na.rm = TRUE),
          stringsAsFactors = FALSE
        )
      }
    }
  }

  tbl3 <- do.call(rbind, dm_summary_rows)
  colnames(tbl3)[4:6] <- c("First Better", "First Signif", "Second Signif")
  print(xtable(tbl3,
               caption = "Summary of Diebold-Mariano tests. Significant wins report BAs where the named dataset has significantly lower out-of-sample squared errors ($p < 0.05$).",
               label = "tab:dm_summary"),
        include.rownames = FALSE,
        file = file.path(TABLE_DIR, "table3_dm_summary.tex"))
}

# --- Table 4: Seasonal R² comparison ---
cat("\n=== Table 4: Seasonal Performance ===\n")

if (file.exists(file.path(OUT_DIR, "seasonal_results.RDS"))) {
  seasonal_df <- readRDS(file.path(OUT_DIR, "seasonal_results.RDS"))

  # Average held-out RMSE by season, region, dataset
  tbl4 <- seasonal_df[, .(mean_RMSE = round(mean(rmse), 4)), by = .(region, dataset, season)]
  tbl4_wide <- dcast(tbl4, region + season ~ dataset, value.var = "mean_RMSE")
  setnames(tbl4_wide, c("era5", "narr", "merra2"), c("ERA5-Land", "NARR", "MERRA2"))
  setcolorder(tbl4_wide, c("region", "season", "ERA5-Land", "NARR", "MERRA2"))

  # Reorder regions and seasons, as in the other tables
  tbl4_wide$region <- factor(tbl4_wide$region, levels = c("east", "west", "ercot"),
                             labels = c("East", "West", "ERCOT"))
  tbl4_wide$season <- factor(tbl4_wide$season,
                             levels = c("Winter", "Spring", "Summer", "Fall"))
  tbl4_wide <- tbl4_wide[order(region, season), ]
  setnames(tbl4_wide, c("region", "season"), c("Region", "Season"))

  print(xtable(tbl4_wide,
               caption = "Average out-of-sample log-demand RMSE by season, reanalysis dataset, and interconnect region (leave-one-year-out cross-validation).",
               label = "tab:seasonal_rmse", digits = 4),
        include.rownames = FALSE, booktabs = TRUE, caption.placement = "top",
        file = file.path(TABLE_DIR, "table4_seasonal_rmse.tex"))
}

# --- Table 5: CV summary (for \input in paper) ---
cat("\n=== Table 5: Cross-Validation Summary ===\n")

if (file.exists(file.path(OUT_DIR, "cv_results.RDS"))) {
  cv_results <- readRDS(file.path(OUT_DIR, "cv_results.RDS"))

  # Build summary: average held-out R2 by region/model/dataset
  cv_all <- read.csv(file.path(TABLE_DIR, "cv_results_all.csv"),
                     stringsAsFactors = FALSE)

  cv_summary_rows <- list()
  for (reg in c("east", "west", "ercot")) {
    for (mod in c("weather", "climate")) {
      r2_col <- paste0(mod, "_test_R2")
      for (ds in c("era5", "narr", "merra2")) {
        sub <- cv_all[cv_all$region == reg & cv_all$dataset == ds, ]
        cv_summary_rows[[length(cv_summary_rows) + 1]] <- data.frame(
          Region = if (reg == "ercot") "ERCOT" else tools::toTitleCase(reg),
          Model = tools::toTitleCase(mod),
          Dataset = ds,
          R2 = round(mean(sub[[r2_col]], na.rm = TRUE), 3),
          stringsAsFactors = FALSE
        )
      }
    }
  }
  cv_summary <- do.call(rbind, cv_summary_rows)
  cv_wide <- reshape(cv_summary, idvar = c("Region", "Model"),
                     timevar = "Dataset", direction = "wide")
  names(cv_wide) <- gsub("R2\\.", "", names(cv_wide))

  # Write as LaTeX
  sink(file.path(TABLE_DIR, "table_cv_summary.tex"))
  cat("\\begin{table}[htbp]\n")
  cat("\\centering\n")
  cat("\\caption{Average out-of-sample $R^2$ ($1 - \\text{SS}_{\\text{res}}/\\text{SS}_{\\text{tot}}$ over the left-out year, leave-one-year-out cross-validation).}\n")
  cat("\\label{tab:cv_summary}\n")
  cat("\\begin{tabular}{llccc}\n")
  cat("\\toprule\n")
  cat("Region & Model & ERA5-Land & NARR & MERRA2 \\\\\n")
  cat("\\midrule\n")
  for (i in seq_len(nrow(cv_wide))) {
    cat(sprintf("%s & %s & %.3f & %.3f & %.3f \\\\\n",
                cv_wide$Region[i], cv_wide$Model[i],
                cv_wide$era5[i], cv_wide$narr[i], cv_wide$merra2[i]))
  }
  cat("\\bottomrule\n")
  cat("\\end{tabular}\n")
  cat("\\end{table}\n")
  sink()
  cat("  Saved table_cv_summary.tex\n")
}

# --- Table 6: DM summary (for \input in paper) ---
cat("\n=== Table 6: DM Summary (formatted) ===\n")

if (file.exists(file.path(OUT_DIR, "dm_results.RDS"))) {
  dm_results <- readRDS(file.path(OUT_DIR, "dm_results.RDS"))

  # Count wins for each comparison and region
  count_wins <- function(dm, positive_is_first_better = FALSE) {
    s <- if (positive_is_first_better) -1 else 1   # sign of loss_diff when the second dataset is better
    first_better  <- sum(s * dm$loss_diff < 0, na.rm = TRUE)
    second_better <- sum(s * dm$loss_diff > 0, na.rm = TRUE)
    first_signif  <- sum(s * dm$loss_diff < 0 & dm$p_value < 0.05, na.rm = TRUE)
    second_signif <- sum(s * dm$loss_diff > 0 & dm$p_value < 0.05, na.rm = TRUE)
    c(first_better, first_signif, second_better, second_signif)
  }

  comparisons <- list(
    list(label1 = "ERA5-Land", label2 = "NARR",   key = "weather_era5_vs_narr",   positive_first = FALSE),
    list(label1 = "ERA5-Land", label2 = "MERRA2", key = "weather_era5_vs_merra2", positive_first = FALSE),
    list(label1 = "NARR",      label2 = "MERRA2", key = "weather_merra2_vs_narr", positive_first = TRUE)
  )
  for (k in seq_along(comparisons)) {
    comparisons[[k]]$vals <- lapply(c(east = "east", west = "west", ercot = "ercot"), function(reg) {
      key <- paste(reg, comparisons[[k]]$key, sep = "_")
      if (is.null(dm_results[[key]])) stop("Missing Diebold-Mariano results: ", key)
      count_wins(dm_results[[key]], comparisons[[k]]$positive_first)
    })
  }

  sink(file.path(TABLE_DIR, "table_dm_summary_main.tex"))
  cat("\\begin{table}[htbp]\n")
  cat("\\centering\n")
  cat("\\caption{Diebold-Mariano test summary (weather model, $p < 0.05$). The hourly out-of-sample loss differential is averaged within seven-day blocks of each left-out year, and the test uses a Newey-West variance of the block means. ``Better'' counts BAs by the sign of the mean loss differential, which can differ from the fold-averaged RMSE ranking of Table~\\ref{tab:cv_summary} and Figure~\\ref{fig:dotwhisker} when two products are nearly tied (one Western BA for ERA5-Land vs.\\ NARR); ``Signif.\\ wins'' counts BAs where the named dataset has significantly lower out-of-sample squared errors.}\n")
  cat("\\label{tab:dm_summary_main}\n")
  cat("\\begin{tabular}{lcccccc}\n")
  cat("\\toprule\n")
  cat(" & \\multicolumn{2}{c}{East} & \\multicolumn{2}{c}{West} & \\multicolumn{2}{c}{ERCOT} \\\\\n")
  cat("\\cmidrule(lr){2-3} \\cmidrule(lr){4-5} \\cmidrule(lr){6-7}\n")
  cat("Comparison & Better & Signif. & Better & Signif. & Better & Signif. \\\\\n")
  cat("\\midrule\n")

  for (comp in comparisons) {
    cat(sprintf("\\multicolumn{7}{l}{\\textit{%s vs.\\ %s}} \\\\\n",
                comp$label1, comp$label2))
    vals <- comp$vals

    cat(sprintf("\\quad %s wins & %d & %d & %d & %d & %d & %d \\\\\n",
                comp$label1,
                vals$east[1], vals$east[2],
                vals$west[1], vals$west[2],
                vals$ercot[1], vals$ercot[2]))
    cat(sprintf("\\quad %s wins & %d & %d & %d & %d & %d & %d \\\\\n",
                comp$label2,
                vals$east[3], vals$east[4],
                vals$west[3], vals$west[4],
                vals$ercot[3], vals$ercot[4]))
    if (!identical(comp, comparisons[[length(comparisons)]])) cat("\\midrule\n")
  }
  cat("\\bottomrule\n")
  cat("\\end{tabular}\n")
  cat("\\end{table}\n")
  sink()
  cat("  Saved table_dm_summary_main.tex\n")
}

cat("\nAll tables generated in:", TABLE_DIR, "\n")
cat("LaTeX files ready for inclusion in the paper.\n")
