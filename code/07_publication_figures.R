# 07_publication_figures.R
# Generate all publication-quality figures for the paper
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

if (!requireNamespace("patchwork", quietly = TRUE)) install.packages("patchwork")
library(patchwork)

cat("Generating publication figures...\n")

# --- Load all results ---
insample <- readRDS(file.path(OUT_DIR, "insample_results.RDS"))

# ============================================================
# Figure 1: Temperature histogram comparison (replicate & improve)
# ============================================================
cat("  Figure 1: Temperature histograms...\n")

ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))

# East IC, all BA-hours pooled (not used in the paper; Figure 1 there is 01c's fig_temp_density)
if ("temp" %in% names(ALL_DATA$east$era5)) {
  temp_era5  <- ALL_DATA$east$era5[, .(temp, dataset = "ERA5-Land")]
  temp_narr  <- ALL_DATA$east$narr[, .(temp, dataset = "NARR")]
  temp_merra2 <- ALL_DATA$east$merra2[, .(temp, dataset = "MERRA2")]

  temp_all <- rbind(temp_era5, temp_narr, temp_merra2)

  fig1 <- ggplot(temp_all, aes(x = temp, fill = dataset, color = dataset)) +
    geom_density(alpha = 0.3, linewidth = 0.8) +
    scale_fill_manual(values = COLORS) +
    scale_color_manual(values = COLORS) +
    labs(x = expression("Temperature ("*degree*"C)"),
         y = "Density",
         title = "Temperature Distribution: ERA5-Land, NARR, and MERRA2 (2016-2018)",
         fill = "Dataset", color = "Dataset") +
    THEME_PUB +
    theme(legend.position = c(0.15, 0.85))

  save_fig(file.path(FIG_DIR, "fig1_temp_distribution.pdf"), fig1,
         width = 8, height = 5, units = "in")
  cat("    Saved fig1_temp_distribution.pdf\n")
} else {
  cat("    Skipped fig1 - 'temp' column not available\n")
}

# ============================================================
# Figure 2: R² comparison bar charts (East IC)
# ============================================================
cat("  Figure 2: R² comparison (East)...\n")

build_r2_plot_data <- function(region, model_col) {
  era5_r2   <- insample[[paste(region, "era5", sep="_")]]$adjr2[, model_col]
  narr_r2   <- insample[[paste(region, "narr", sep="_")]]$adjr2[, model_col]
  merra2_r2 <- insample[[paste(region, "merra2", sep="_")]]$adjr2[, model_col]

  n <- length(era5_r2)
  dt <- data.table(
    BA = rep(1:n, 3),
    R2 = c(era5_r2, narr_r2, merra2_r2),
    Dataset = rep(c("ERA5-Land", "NARR", "MERRA2"), each = n),
    diff_max = rep(pmax(abs(era5_r2 - narr_r2), abs(merra2_r2 - narr_r2)), 3)
  )
  return(dt)
}

# East IC - Weather Model
plot_east_w <- build_r2_plot_data("east", 2)

# R² difference plot
diff_east <- data.table(
  BA = 1:N_BA,
  `ERA5-Land` = insample$east_era5$adjr2[, 2] - insample$east_narr$adjr2[, 2],
  MERRA2 = insample$east_merra2$adjr2[, 2] - insample$east_narr$adjr2[, 2]
)
diff_east[, diff_max := pmax(abs(`ERA5-Land`), abs(MERRA2))]
diff_east_long <- melt(diff_east, id.vars = c("BA", "diff_max"),
                       variable.name = "Comparison", value.name = "R2_diff")

p2a <- ggplot(diff_east_long, aes(x = reorder(as.factor(BA), diff_max), y = R2_diff, fill = Comparison)) +
  geom_bar(stat = "identity", position = "dodge", alpha = 0.7, width = 0.6) +
  scale_fill_manual(values = COLORS[c("ERA5-Land", "MERRA2")]) +
  coord_flip() +
  labs(x = "BA", y = expression(Delta~"Adj. R² (vs. NARR)"),
       title = "Weather Model: R² Difference (vs. NARR)") +
  geom_hline(yintercept = 0, linetype = "dashed", color = "grey50") +
  THEME_PUB +
  theme(legend.position = "bottom")

# R² absolute values
p2b <- ggplot(plot_east_w, aes(x = reorder(as.factor(BA), diff_max), y = R2, color = Dataset)) +
  geom_point(size = 2.5, alpha = 0.8) +
  scale_color_manual(values = COLORS) +
  coord_flip() +
  labs(x = "", y = "Adjusted R²",
       title = "Weather Model: Adjusted R²") +
  THEME_PUB +
  theme(legend.position = "bottom")

fig2_east <- p2a + p2b + plot_layout(widths = c(1, 2))

save_fig(file.path(FIG_DIR, "fig2_r2_east_weather.pdf"), fig2_east,
       width = 12, height = 7, units = "in")
cat("    Saved fig2_r2_east_weather.pdf\n")

# ============================================================
# Figure 3: R² comparison (West IC)
# ============================================================
cat("  Figure 3: R² comparison (West)...\n")

plot_west_w <- build_r2_plot_data("west", 2)

diff_west <- data.table(
  BA = 1:N_BA,
  `ERA5-Land` = insample$west_era5$adjr2[, 2] - insample$west_narr$adjr2[, 2],
  MERRA2 = insample$west_merra2$adjr2[, 2] - insample$west_narr$adjr2[, 2]
)
diff_west[, diff_max := pmax(abs(`ERA5-Land`), abs(MERRA2))]
diff_west_long <- melt(diff_west, id.vars = c("BA", "diff_max"),
                       variable.name = "Comparison", value.name = "R2_diff")

p3a <- ggplot(diff_west_long, aes(x = reorder(as.factor(BA), diff_max), y = R2_diff, fill = Comparison)) +
  geom_bar(stat = "identity", position = "dodge", alpha = 0.7, width = 0.6) +
  scale_fill_manual(values = COLORS[c("ERA5-Land", "MERRA2")]) +
  coord_flip() +
  labs(x = "BA", y = expression(Delta~"Adj. R² (vs. NARR)"),
       title = "Weather Model: R² Difference (vs. NARR)") +
  geom_hline(yintercept = 0, linetype = "dashed", color = "grey50") +
  THEME_PUB +
  theme(legend.position = "bottom")

p3b <- ggplot(plot_west_w, aes(x = reorder(as.factor(BA), diff_max), y = R2, color = Dataset)) +
  geom_point(size = 2.5, alpha = 0.8) +
  scale_color_manual(values = COLORS) +
  coord_flip() +
  labs(x = "", y = "Adjusted R²",
       title = "Weather Model: Adjusted R²") +
  THEME_PUB +
  theme(legend.position = "bottom")

fig3_west <- p3a + p3b + plot_layout(widths = c(1, 2))

save_fig(file.path(FIG_DIR, "fig3_r2_west_weather.pdf"), fig3_west,
       width = 12, height = 7, units = "in")
cat("    Saved fig3_r2_west_weather.pdf\n")

# ============================================================
# Figure 4: Climate model comparison (East + West combined)
# ============================================================
cat("  Figure 4: Climate model R² comparison...\n")

plot_east_c <- build_r2_plot_data("east", 3)
plot_west_c <- build_r2_plot_data("west", 3)
plot_east_c$region <- "East"
plot_west_c$region <- "West"

p4a <- ggplot(plot_east_c, aes(x = reorder(as.factor(BA), diff_max), y = R2, color = Dataset)) +
  geom_point(size = 2.5, alpha = 0.8) +
  scale_color_manual(values = COLORS) +
  coord_flip() +
  labs(x = "BA", y = "Adjusted R²", title = "Climate Model: East IC") +
  THEME_PUB + theme(legend.position = "none")

p4b <- ggplot(plot_west_c, aes(x = reorder(as.factor(BA), diff_max), y = R2, color = Dataset)) +
  geom_point(size = 2.5, alpha = 0.8) +
  scale_color_manual(values = COLORS) +
  coord_flip() +
  labs(x = "BA", y = "Adjusted R²", title = "Climate Model: West IC") +
  THEME_PUB + theme(legend.position = "bottom")

fig4 <- p4a + p4b

save_fig(file.path(FIG_DIR, "fig4_r2_climate_model.pdf"), fig4,
       width = 12, height = 7, units = "in")
cat("    Saved fig4_r2_climate_model.pdf\n")

# ============================================================
# Figure 5: Seasonal R² heatmap
# ============================================================
cat("  Figure 5: Seasonal performance heatmap...\n")

if (file.exists(file.path(OUT_DIR, "seasonal_results.RDS"))) {
  seasonal_df <- readRDS(file.path(OUT_DIR, "seasonal_results.RDS"))

  # Average RMSE difference (ERA5 - NARR) by season and region
  seasonal_diff <- seasonal_df[dataset %in% c("era5", "narr"), ]
  seasonal_wide <- dcast(seasonal_diff, BA + region + season ~ dataset, value.var = "rmse")
  seasonal_wide[, rmse_diff := era5 - narr]  # negative = ERA5 better

  # Aggregate
  seasonal_agg <- seasonal_wide[, .(mean_diff = mean(rmse_diff)), by = .(region, season)]
  seasonal_agg$season <- factor(seasonal_agg$season,
                                levels = c("Winter", "Spring", "Summer", "Fall"))

  fig5 <- ggplot(seasonal_agg, aes(x = season, y = toupper(region), fill = mean_diff)) +
    geom_tile(color = "white", linewidth = 1) +
    geom_text(aes(label = sprintf("%.4f", mean_diff)), size = 4) +
    scale_fill_gradient2(low = "#2166AC", mid = "white", high = "#B2182B",
                         midpoint = 0, name = "RMSE Diff\n(ERA5 - NARR)") +
    labs(x = "Season", y = "Region",
         title = "Seasonal RMSE Difference: ERA5-Land vs. NARR",
         subtitle = "Negative (blue) = ERA5-Land performs better") +
    THEME_PUB +
    theme(panel.grid = element_blank())

  save_fig(file.path(FIG_DIR, "fig5_seasonal_heatmap.pdf"), fig5,
         width = 8, height = 4, units = "in")
  cat("    Saved fig5_seasonal_heatmap.pdf\n")
}

# ============================================================
# Figure 6: Spatial resolution vs R² scatter
# ============================================================
cat("  Figure 6: Resolution vs R² relationship...\n")

# Summary data
res_r2 <- data.table(
  Dataset = c("ERA5-Land", "NARR", "MERRA2"),
  Resolution_km = c(9, 32, 50)
)

# Add average R² for east and west
for (ds_short in c("era5", "narr", "merra2")) {
  ds_label <- case_when(ds_short == "era5" ~ "ERA5-Land",
                        ds_short == "narr" ~ "NARR",
                        ds_short == "merra2" ~ "MERRA2")
  east_r2 <- mean(insample[[paste("east", ds_short, sep="_")]]$adjr2[, 2])
  west_r2 <- mean(insample[[paste("west", ds_short, sep="_")]]$adjr2[, 2])
  res_r2[Dataset == ds_label, `:=`(East_R2 = east_r2, West_R2 = west_r2,
                                    Overall_R2 = (east_r2 + west_r2) / 2)]
}

res_r2_long <- melt(res_r2, id.vars = c("Dataset", "Resolution_km"),
                    measure.vars = c("East_R2", "West_R2"),
                    variable.name = "Region", value.name = "R2")
res_r2_long$Region <- gsub("_R2", "", res_r2_long$Region)

fig6 <- ggplot(res_r2_long, aes(x = Resolution_km, y = R2, color = Region, shape = Dataset)) +
  geom_point(size = 4) +
  geom_line(aes(group = Region), linetype = "dashed", alpha = 0.5) +
  scale_x_reverse() +
  scale_color_manual(values = c("East" = "#E41A1C", "West" = "#377EB8")) +
  labs(x = "Spatial Resolution (km, reversed)",
       y = "Average Adjusted R²",
       title = "Relationship Between Dataset Resolution and Model Fit") +
  THEME_PUB

save_fig(file.path(FIG_DIR, "fig6_resolution_vs_r2.pdf"), fig6,
       width = 7, height = 5, units = "in")
cat("    Saved fig6_resolution_vs_r2.pdf\n")

# ============================================================
# Figure 7: DM test visualization
# ============================================================
cat("  Figure 7: Diebold-Mariano test results...\n")

if (file.exists(file.path(OUT_DIR, "dm_results.RDS"))) {
  dm_results <- readRDS(file.path(OUT_DIR, "dm_results.RDS"))

  # ERA5 vs NARR for East and West
  dm_east <- dm_results$east_weather_era5_vs_narr
  dm_west <- dm_results$west_weather_era5_vs_narr

  if (!is.null(dm_east) && !is.null(dm_west)) {
    dm_east$region <- "East"
    dm_west$region <- "West"
    dm_combined <- rbind(dm_east, dm_west)
    dm_combined$signif_color <- ifelse(dm_combined$p_value < 0.05, "Significant", "Not significant")
    # Sort the bars within each panel by that panel's own statistics
    dm_combined$ba_key <- reorder(paste(dm_combined$region, dm_combined$BA), dm_combined$test_stat)
    dm_ercot <- dm_results$ercot_weather_era5_vs_narr

    fig7 <- ggplot(dm_combined, aes(x = test_stat, y = ba_key, fill = signif_color)) +
      geom_col(alpha = 0.7) +
      facet_wrap(~region, scales = "free_y") +
      scale_y_discrete(labels = function(x) sub("^\\S+ ", "", x)) +
      geom_vline(xintercept = c(-1.96, 1.96), linetype = "dashed", color = "grey50") +
      scale_fill_manual(values = c("Significant" = "#E41A1C", "Not significant" = "grey70")) +
      labs(y = "BA", x = "DM Test Statistic",
           title = "Diebold-Mariano Test: ERA5-Land vs. NARR (weekly mean loss differentials)",
           subtitle = sprintf("Negative = ERA5-Land has lower forecast errors. Dashed lines = 5%% significance. ERCOT (one BA, not shown): %.2f.",
                              dm_ercot$test_stat),
           fill = "") +
      THEME_PUB +
      theme(legend.position = "bottom")

    save_fig(file.path(FIG_DIR, "fig7_dm_test.pdf"), fig7,
           width = 12, height = 7, units = "in")
    cat("    Saved fig7_dm_test.pdf\n")
  }
}

cat("\nAll figures generated in:", FIG_DIR, "\n")
