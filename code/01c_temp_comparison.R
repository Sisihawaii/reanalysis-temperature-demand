# 01c_temp_comparison.R
# Direct temperature comparison across the three reanalysis datasets
# This should come BEFORE demand model results in the paper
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

if (!requireNamespace("patchwork", quietly = TRUE)) install.packages("patchwork")
library(patchwork)

cat("Running direct temperature comparison...\n")

# Use aligned data for consistency
ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))

# ============================================================
# 1. Summary statistics: mean, sd, min, max temperature by BA
# ============================================================
cat("\n=== Temperature Summary Statistics ===\n")

temp_stats <- list()
REGIONS  <- c("east", "west", "ercot")
BA_IDS   <- lapply(setNames(REGIONS, REGIONS), function(reg) sort(unique(ALL_DATA[[reg]]$era5$sf_id)))
REG_LABEL <- c(east = "East", west = "West", ercot = "ERCOT")

for (reg in REGIONS) {
  for (ds in c("era5", "narr", "merra2")) {
    dt <- ALL_DATA[[reg]][[ds]]
    for (i in BA_IDS[[reg]]) {
      ba_data <- dt[sf_id == i, ]
      temp_stats[[paste(reg, ds, i, sep = "_")]] <- data.frame(
        BA = i, region = reg, dataset = ds,
        mean_temp = mean(ba_data$temp),
        sd_temp = sd(ba_data$temp),
        min_temp = min(ba_data$temp),
        max_temp = max(ba_data$temp),
        mean_cdh = mean(ba_data$cdh_18),
        mean_hdh = mean(ba_data$hdh_18),
        n_obs = nrow(ba_data),
        stringsAsFactors = FALSE
      )
    }
  }
}

temp_stats_df <- rbindlist(temp_stats)

# Print summary by region and dataset
cat("\n--- Average across BAs ---\n")
summary_agg <- temp_stats_df[, .(
  mean_temp = mean(mean_temp),
  sd_temp = mean(sd_temp),
  mean_cdh = mean(mean_cdh),
  mean_hdh = mean(mean_hdh)
), by = .(region, dataset)]
print(summary_agg)

# ============================================================
# 2. Pairwise correlations between datasets (per BA)
# ============================================================
cat("\n=== Pairwise Temperature Correlations ===\n")

corr_results <- list()

for (reg in REGIONS) {
  for (i in BA_IDS[[reg]]) {
    era5_temp <- ALL_DATA[[reg]]$era5[sf_id == i, temp]
    narr_temp <- ALL_DATA[[reg]]$narr[sf_id == i, temp]
    merra2_temp <- ALL_DATA[[reg]]$merra2[sf_id == i, temp]

    corr_results[[paste(reg, i, sep = "_")]] <- data.frame(
      BA = i, region = reg,
      cor_era5_narr = cor(era5_temp, narr_temp),
      cor_era5_merra2 = cor(era5_temp, merra2_temp),
      cor_narr_merra2 = cor(narr_temp, merra2_temp),
      stringsAsFactors = FALSE
    )
  }
}

corr_df <- rbindlist(corr_results)

cat("\n--- Average pairwise correlations ---\n")
corr_agg <- corr_df[, .(
  ERA5_NARR = mean(cor_era5_narr),
  ERA5_MERRA2 = mean(cor_era5_merra2),
  NARR_MERRA2 = mean(cor_narr_merra2)
), by = region]
print(corr_agg)

cat("\n--- Range of correlations ---\n")
corr_range <- corr_df[, .(
  ERA5_NARR_min = min(cor_era5_narr),
  ERA5_NARR_max = max(cor_era5_narr),
  ERA5_MERRA2_min = min(cor_era5_merra2),
  ERA5_MERRA2_max = max(cor_era5_merra2)
), by = region]
print(corr_range)

# ============================================================
# 2b. Correlations after removing the calendar controls of the demand model
# ============================================================
# The raw hourly series are dominated by the diurnal and seasonal cycles, which every product
# shares. The demand model identifies the weather coefficients from the variation left after its
# calendar controls, so the products are also compared on the residuals of each series from a
# regression on those controls (trend and the interacted hour-of-day, hour-of-year and day-of-week
# splines): pairwise correlations of the residualized temperature, CDH and HDH, and the ratio of
# each product's residual standard deviation to ERA5-Land's.
cat("\n=== Correlations of the residualized series (calendar controls removed) ===\n")
CAL_FORMULA <- ~ trend1 + ns(hour, df = HOUR_DF) * ns(yhour, df = YHOUR_DF) * factor(weekdaynum)
resid_results <- list()
for (reg in REGIONS) {
  for (i in BA_IDS[[reg]]) {
    d <- lapply(c("era5", "narr", "merra2"), function(ds) ALL_DATA[[reg]][[ds]][sf_id == i])
    stopifnot(identical(d[[1]]$date_time, d[[2]]$date_time), identical(d[[1]]$date_time, d[[3]]$date_time))
    q <- qr(model.matrix(CAL_FORMULA, d[[1]]))   # the calendar design is identical across products
    r <- lapply(d, function(x) list(temp = qr.resid(q, x$temp), cdh = qr.resid(q, x$cdh_18), hdh = qr.resid(q, x$hdh_18)))
    names(r) <- c("era5", "narr", "merra2")
    for (pr in list(c("era5", "narr"), c("era5", "merra2"), c("narr", "merra2"))) {
      resid_results[[length(resid_results) + 1]] <- data.table(
        region = reg, BA = i, pair = paste(pr, collapse = "_"),
        cor_temp_resid = cor(r[[pr[1]]]$temp, r[[pr[2]]]$temp),
        cor_cdh_resid = cor(r[[pr[1]]]$cdh, r[[pr[2]]]$cdh),
        cor_hdh_resid = cor(r[[pr[1]]]$hdh, r[[pr[2]]]$hdh),
        sd_ratio_temp_resid = sd(r[[pr[2]]]$temp) / sd(r[[pr[1]]]$temp),
        sd_temp_resid_first = sd(r[[pr[1]]]$temp), sd_temp_raw_first = sd(d[[match(pr[1], names(r))]]$temp))
    }
  }
}
resid_df <- rbindlist(resid_results)
resid_summary <- resid_df[, .(n_ba = .N, cor_temp_resid = mean(cor_temp_resid), cor_cdh_resid = mean(cor_cdh_resid),
                              cor_hdh_resid = mean(cor_hdh_resid), sd_ratio_temp_resid = mean(sd_ratio_temp_resid),
                              share_of_temp_variance_left = mean(sd_temp_resid_first^2 / sd_temp_raw_first^2)),
                          by = .(region, pair)]
print(resid_summary[, lapply(.SD, function(v) if (is.numeric(v)) round(v, 3) else v)])
fwrite(resid_df, file.path(TABLE_DIR, "temp_residual_correlations.csv"))
fwrite(resid_summary, file.path(TABLE_DIR, "temp_residual_summary.csv"))

# ============================================================
# 3. Temperature bias: dataset differences (per BA)
# ============================================================
cat("\n=== Temperature Bias (Mean Differences) ===\n")

bias_results <- list()

for (reg in REGIONS) {
  for (i in BA_IDS[[reg]]) {
    era5_temp <- ALL_DATA[[reg]]$era5[sf_id == i, temp]
    narr_temp <- ALL_DATA[[reg]]$narr[sf_id == i, temp]
    merra2_temp <- ALL_DATA[[reg]]$merra2[sf_id == i, temp]

    bias_results[[paste(reg, i, sep = "_")]] <- data.frame(
      BA = i, region = reg,
      bias_era5_narr = mean(era5_temp - narr_temp),
      bias_era5_merra2 = mean(era5_temp - merra2_temp),
      bias_narr_merra2 = mean(narr_temp - merra2_temp),
      mae_era5_narr = mean(abs(era5_temp - narr_temp)),
      mae_era5_merra2 = mean(abs(era5_temp - merra2_temp)),
      mae_narr_merra2 = mean(abs(narr_temp - merra2_temp)),
      rmsd_era5_narr = sqrt(mean((era5_temp - narr_temp)^2)),
      rmsd_era5_merra2 = sqrt(mean((era5_temp - merra2_temp)^2)),
      rmsd_narr_merra2 = sqrt(mean((narr_temp - merra2_temp)^2)),
      stringsAsFactors = FALSE
    )
  }
}

bias_df <- rbindlist(bias_results)

cat("\n--- Average bias (dataset1 - dataset2, degrees C) ---\n")
bias_agg <- bias_df[, .(
  bias_ERA5_NARR = round(mean(bias_era5_narr), 3),
  bias_ERA5_MERRA2 = round(mean(bias_era5_merra2), 3),
  MAE_ERA5_NARR = round(mean(mae_era5_narr), 3),
  MAE_ERA5_MERRA2 = round(mean(mae_era5_merra2), 3),
  RMSD_ERA5_NARR = round(mean(rmsd_era5_narr), 3),
  RMSD_ERA5_MERRA2 = round(mean(rmsd_era5_merra2), 3)
), by = region]
print(bias_agg)

# ============================================================
# 4. CDH/HDH comparison
# ============================================================
cat("\n=== CDH and HDH Comparison ===\n")

dd_results <- list()

for (reg in REGIONS) {
  for (i in BA_IDS[[reg]]) {
    era5_ba <- ALL_DATA[[reg]]$era5[sf_id == i, ]
    narr_ba <- ALL_DATA[[reg]]$narr[sf_id == i, ]
    merra2_ba <- ALL_DATA[[reg]]$merra2[sf_id == i, ]

    dd_results[[paste(reg, i, sep = "_")]] <- data.frame(
      BA = i, region = reg,
      cor_cdh_era5_narr = cor(era5_ba$cdh_18, narr_ba$cdh_18),
      cor_cdh_era5_merra2 = cor(era5_ba$cdh_18, merra2_ba$cdh_18),
      cor_hdh_era5_narr = cor(era5_ba$hdh_18, narr_ba$hdh_18),
      cor_hdh_era5_merra2 = cor(era5_ba$hdh_18, merra2_ba$hdh_18),
      stringsAsFactors = FALSE
    )
  }
}

dd_df <- rbindlist(dd_results)

cat("\n--- Average CDH/HDH correlations ---\n")
dd_agg <- dd_df[, .(
  CDH_ERA5_NARR = round(mean(cor_cdh_era5_narr), 4),
  CDH_ERA5_MERRA2 = round(mean(cor_cdh_era5_merra2), 4),
  HDH_ERA5_NARR = round(mean(cor_hdh_era5_narr), 4),
  HDH_ERA5_MERRA2 = round(mean(cor_hdh_era5_merra2), 4)
), by = region]
print(dd_agg)

# ============================================================
# 5. Figures
# ============================================================
cat("\nGenerating temperature comparison figures...\n")

# --- Figure: Temperature density by dataset (all BA-hours of each region pooled) ---
DS_LABEL <- c(era5 = "ERA5-Land", narr = "NARR", merra2 = "MERRA2")
temp_plot_data <- rbindlist(lapply(REGIONS, function(reg) rbindlist(lapply(names(DS_LABEL), function(ds)
  ALL_DATA[[reg]][[ds]][, .(temp, dataset = DS_LABEL[[ds]], region = REG_LABEL[[reg]])]))))
temp_plot_data[, region := factor(region, levels = REG_LABEL)]

fig_temp <- ggplot(temp_plot_data, aes(x = temp, color = dataset)) +
  geom_density(linewidth = 0.7, alpha = 0.8) +
  facet_wrap(~region) +
  scale_color_manual(values = COLORS) +
  labs(x = expression("Population-Weighted Temperature ("*degree*"C)"),
       y = "Density",
       color = "Dataset") +
  THEME_PUB +
  theme(legend.position = "bottom")

save_fig(file.path(FIG_DIR, "fig_temp_density.pdf"), fig_temp,
       width = 12, height = 4.5, units = "in")
cat("  Saved fig_temp_density.pdf\n")

# --- Figure: Temperature scatter (ERA5 vs NARR, ERA5 vs MERRA2) for one BA ---
ba1_era5 <- ALL_DATA$east$era5[sf_id == 1, .(temp)]
ba1_narr <- ALL_DATA$east$narr[sf_id == 1, .(temp)]
ba1_merra2 <- ALL_DATA$east$merra2[sf_id == 1, .(temp)]

scatter_data <- data.frame(
  ERA5 = ba1_era5$temp,
  NARR = ba1_narr$temp,
  MERRA2 = ba1_merra2$temp
)

p_scatter1 <- ggplot(scatter_data, aes(x = ERA5, y = NARR)) +
  geom_point(alpha = 0.02, size = 0.3, color = COLORS["NARR"]) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "red") +
  labs(x = expression("ERA5-Land Temperature ("*degree*"C)"),
       y = expression("NARR Temperature ("*degree*"C)"),
       title = sprintf("r = %.4f", cor(scatter_data$ERA5, scatter_data$NARR))) +
  coord_equal() +
  THEME_PUB

p_scatter2 <- ggplot(scatter_data, aes(x = ERA5, y = MERRA2)) +
  geom_point(alpha = 0.02, size = 0.3, color = COLORS["MERRA2"]) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "red") +
  labs(x = expression("ERA5-Land Temperature ("*degree*"C)"),
       y = expression("MERRA2 Temperature ("*degree*"C)"),
       title = sprintf("r = %.4f", cor(scatter_data$ERA5, scatter_data$MERRA2))) +
  coord_equal() +
  THEME_PUB

fig_scatter <- p_scatter1 + p_scatter2
save_fig(file.path(FIG_DIR, "fig_temp_scatter_ba1.pdf"), fig_scatter,
       width = 10, height = 5, units = "in")
cat("  Saved fig_temp_scatter_ba1.pdf\n")

# --- Figure: pairwise temperature correlations by BA, as measured and residualized ---
# A dot plot in place of the former heatmap: the raw correlations all lie between 0.978 and
# 0.996, so a colour scale with printed values was unreadable. Panel A: hourly population-
# weighted temperature as measured; panel B: after the demand model's calendar controls are
# removed (resid_df above), where the products differ more. Rows are sorted within each
# interconnect by the residualized ERA5-Land vs NARR correlation, highest at the top.
PAIR_LAB <- c(era5_narr = "ERA5-Land vs NARR", era5_merra2 = "ERA5-Land vs MERRA2", narr_merra2 = "NARR vs MERRA2")
raw_long <- melt(corr_df, id.vars = c("BA", "region"),
                 measure.vars = c("cor_era5_narr", "cor_era5_merra2", "cor_narr_merra2"),
                 variable.name = "pair", value.name = "correlation")
raw_long[, pair := sub("^cor_", "", as.character(pair))]
raw_long[, panel := "A. Hourly temperature as measured"]
res_long <- resid_df[, .(BA, region, pair, correlation = cor_temp_resid, panel = "B. After the model's calendar controls")]
cor_long <- rbind(raw_long[, .(BA, region, pair, correlation, panel)], res_long)
stopifnot(nrow(cor_long) == 2 * 3 * 31, !anyNA(cor_long$correlation))
ord <- res_long[pair == "era5_narr"][order(factor(region, levels = c("east", "west", "ercot")), -correlation)]
cor_long[, row := factor(paste(region, BA), levels = rev(paste(ord$region, ord$BA)))]
cor_long[, region := factor(REG_LABEL[region], levels = REG_LABEL)]
cor_long[, pair := factor(PAIR_LAB[pair], levels = PAIR_LAB)]

fig_corr <- ggplot(cor_long, aes(x = correlation, y = row, color = pair, shape = pair)) +
  geom_point(size = 2.2) +
  facet_grid(region ~ panel, scales = "free", space = "free_y") +
  scale_y_discrete(labels = function(l) sub("^[a-z]+ ", "", l)) +
  scale_color_manual(values = c(COLORS[["NARR"]], COLORS[["MERRA2"]], "grey45")) +
  scale_shape_manual(values = c(17, 15, 16)) +
  labs(x = "Correlation", y = "Balancing authority", color = NULL, shape = NULL) +
  THEME_PUB +
  theme(legend.position = "bottom", strip.text = element_text(face = "bold"),
        strip.text.y = element_text(angle = 0), panel.grid.minor = element_blank())

save_fig(file.path(FIG_DIR, "fig_temp_correlation.pdf"), fig_corr,
       width = 9, height = 7.5, units = "in")
cat("  Saved fig_temp_correlation.pdf\n")

# ============================================================
# 6. LaTeX summary table
# ============================================================
if (!requireNamespace("xtable", quietly = TRUE)) install.packages("xtable")
library(xtable)

# Combined summary table
temp_summary <- temp_stats_df[, .(
  `Mean Temp` = round(mean(mean_temp), 1),
  `SD Temp` = round(mean(sd_temp), 1),
  `Mean CDH` = round(mean(mean_cdh), 2),
  `Mean HDH` = round(mean(mean_hdh), 2)
), by = .(region, dataset)]

temp_summary$dataset <- case_when(
  temp_summary$dataset == "era5" ~ "ERA5-Land",
  temp_summary$dataset == "narr" ~ "NARR",
  temp_summary$dataset == "merra2" ~ "MERRA2"
)
temp_summary$region <- REG_LABEL[temp_summary$region]
setnames(temp_summary, c("region", "dataset"), c("Region", "Dataset"))

# Print each column with the decimals it was rounded to
print(xtable(temp_summary,
             caption = paste("Average temperature statistics by reanalysis dataset and interconnect (2016--2018):",
                             "means across balancing authorities of each BA's mean and standard deviation of hourly",
                             "temperature ($^\\circ$C) and of its mean hourly CDH and HDH (degree-hours, 18$^\\circ$C base)."),
             label = "tab:temp_summary", digits = c(0, 0, 0, 1, 1, 2, 2)),
      include.rownames = FALSE, booktabs = TRUE, caption.placement = "top",
      file = file.path(TABLE_DIR, "table_temp_summary.tex"))

# ============================================================
# Save all results
# ============================================================
temp_comparison <- list(
  stats = temp_stats_df,
  correlations = corr_df,
  bias = bias_df,
  dd_correlations = dd_df
)
saveRDS(temp_comparison, file.path(OUT_DIR, "temp_comparison.RDS"))
fwrite(temp_stats_df, file.path(TABLE_DIR, "temp_stats.csv"))
fwrite(corr_df, file.path(TABLE_DIR, "temp_correlations.csv"))
fwrite(bias_df, file.path(TABLE_DIR, "temp_bias.csv"))

cat("\nTemperature comparison complete. Results saved.\n")
