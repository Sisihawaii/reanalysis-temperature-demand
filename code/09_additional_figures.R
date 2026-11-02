# 09_additional_figures.R
# Generate additional publication-quality figures
# Prerequisites: Run 01-05 first (needs CSV outputs)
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

if (!requireNamespace("patchwork", quietly = TRUE)) install.packages("patchwork")
library(patchwork)

cat("Generating additional publication figures...\n")

# ============================================================
# Figure A: Dot-and-whisker plot -- held-out RMSE for all 31 BAs
# ============================================================
cat("  Dot-and-whisker: held-out RMSE for all BAs...\n")

cv_all <- read.csv(file.path(TABLE_DIR, "cv_results_all.csv"),
                   stringsAsFactors = FALSE)

# Create dataset label
cv_all$dataset_label <- factor(cv_all$dataset,
                               levels = c("era5", "narr", "merra2"),
                               labels = c("ERA5-Land", "NARR", "MERRA2"))
cv_all$region_label <- factor(cv_all$region,
                              levels = c("east", "west", "ercot"),
                              labels = c("Eastern IC", "Western IC", "ERCOT"))

# Cleveland dot plot: RMSE by BA, colored by dataset
p_dot <- ggplot(cv_all[cv_all$region != "ercot", ],
                aes(x = weather_test_RMSE, y = factor(BA),
                    color = dataset_label, shape = dataset_label)) +
  geom_point(size = 2.5, position = position_dodge(width = 0.6)) +
  facet_wrap(~ region_label, scales = "free_y", ncol = 2) +
  scale_color_manual(values = COLORS) +
  scale_shape_manual(values = c(16, 17, 15)) +
  labs(x = "Held-out log-demand RMSE",
       y = "Balancing Authority",
       color = "Dataset", shape = "Dataset") +
  THEME_PUB +
  theme(legend.position = "bottom",
        strip.text = element_text(face = "bold"))

ggsave(file.path(FIG_DIR, "fig_dotwhisker_rmse.pdf"), p_dot,
       width = 8, height = 7, units = "in")
cat("    Saved fig_dotwhisker_rmse.pdf\n")


# ============================================================
# Figure B: Seasonal RMSE heatmap (ERA5 - NARR difference)
# ============================================================
cat("  Seasonal RMSE heatmap...\n")

seasonal <- read.csv(file.path(TABLE_DIR, "seasonal_results.csv"),
                     stringsAsFactors = FALSE)

# Compute ERA5 - NARR RMSE difference per BA per season
era5_s <- seasonal[seasonal$dataset == "era5", c("season", "rmse", "BA", "region")]
narr_s <- seasonal[seasonal$dataset == "narr", c("season", "rmse", "BA", "region")]
names(era5_s)[2] <- "rmse_era5"
names(narr_s)[2] <- "rmse_narr"
diff_s <- merge(era5_s, narr_s, by = c("season", "BA", "region"))
diff_s$rmse_diff <- diff_s$rmse_era5 - diff_s$rmse_narr  # negative = ERA5 better

diff_s$season <- factor(diff_s$season,
                        levels = c("Winter", "Spring", "Summer", "Fall"))
# Exclude ERCOT (single BA, not meaningful in heatmap)
diff_s <- diff_s[diff_s$region != "ercot", ]
diff_s$region_label <- factor(diff_s$region,
                              levels = c("east", "west"),
                              labels = c("Eastern IC", "Western IC"))

# Symmetric color limits
max_abs <- max(abs(diff_s$rmse_diff), na.rm = TRUE)

p_heat <- ggplot(diff_s, aes(x = season, y = factor(BA), fill = rmse_diff)) +
  geom_tile(color = "white", linewidth = 0.3) +
  geom_text(aes(label = sprintf("%.3f", rmse_diff)), size = 2.3) +
  facet_wrap(~ region_label, scales = "free_y", ncol = 2) +
  scale_fill_gradient2(low = "#2166AC", mid = "white", high = "#B2182B",
                       midpoint = 0, limits = c(-max_abs, max_abs),
                       name = expression(Delta*" RMSE")) +
  labs(x = "Season",
       y = "Balancing Authority",
       title = "ERA5-Land minus NARR: held-out log-demand RMSE difference") +
  THEME_PUB +
  theme(legend.position = "right",
        strip.text = element_text(face = "bold"),
        axis.text.x = element_text(angle = 0))

ggsave(file.path(FIG_DIR, "fig_seasonal_heatmap.pdf"), p_heat,
       width = 9, height = 7, units = "in")
cat("    Saved fig_seasonal_heatmap.pdf\n")


# ============================================================
# Figure C: Spline robustness heatmap
# ============================================================
cat("  Spline robustness heatmap...\n")

spline_df <- read.csv(file.path(TABLE_DIR, "robustness_spline_df.csv"),
                      stringsAsFactors = FALSE)

p_spline <- ggplot(spline_df,
                   aes(x = factor(yhour_df), y = factor(hour_df),
                       fill = diff_era5_narr)) +
  geom_tile(color = "white", linewidth = 0.5) +
  geom_text(aes(label = sprintf("%.4f", diff_era5_narr)), size = 3.2) +
  scale_fill_gradient2(low = "#D73027", mid = "#FFFFBF", high = "#1A9850",
                       midpoint = 0,
                       name = expression(Delta*R^2)) +
  labs(x = "Hour-of-year spline df",
       y = "Hour-of-day spline df",
       title = expression("ERA5-Land minus NARR: in-sample adjusted " * R^2 * " difference")) +
  THEME_PUB +
  theme(legend.position = "right")

ggsave(file.path(FIG_DIR, "fig_spline_robustness.pdf"), p_spline,
       width = 6, height = 5, units = "in")
cat("    Saved fig_spline_robustness.pdf\n")


# ============================================================
# Figure D: Taylor-style diagram (temperature comparison)
# ============================================================
cat("  Taylor-style diagram...\n")

temp_stats <- read.csv(file.path(TABLE_DIR, "temp_stats.csv"),
                       stringsAsFactors = FALSE)
temp_corr  <- read.csv(file.path(TABLE_DIR, "temp_correlations.csv"),
                       stringsAsFactors = FALSE)

# Build Taylor diagram data: for each BA, compute correlation and SD ratio
# relative to ERA5-Land (reference)
# We need: correlation with reference, SD ratio (dataset SD / reference SD)

taylor_rows <- list()
for (i in seq_len(nrow(temp_stats))) {
  if (temp_stats$dataset[i] == "era5") next
  ba  <- temp_stats$BA[i]
  reg <- temp_stats$region[i]
  ds  <- temp_stats$dataset[i]

  ref_row <- temp_stats[temp_stats$BA == ba & temp_stats$region == reg &
                        temp_stats$dataset == "era5", ]
  if (nrow(ref_row) == 0) next

  sd_ratio <- temp_stats$sd_temp[i] / ref_row$sd_temp

  cor_col <- if (ds == "narr") "cor_era5_narr" else "cor_era5_merra2"
  cor_row <- temp_corr[temp_corr$BA == ba & temp_corr$region == reg, ]
  if (nrow(cor_row) == 0) next
  r <- cor_row[[cor_col]]

  taylor_rows[[length(taylor_rows) + 1]] <- data.frame(
    BA = ba, region = reg, dataset = ds,
    correlation = r, sd_ratio = sd_ratio,
    stringsAsFactors = FALSE
  )
}
taylor_df <- do.call(rbind, taylor_rows)
taylor_df$dataset_label <- factor(taylor_df$dataset,
                                  levels = c("narr", "merra2"),
                                  labels = c("NARR", "MERRA2"))
taylor_df$region_label <- factor(taylor_df$region,
                                 levels = c("east", "west"),
                                 labels = c("Eastern IC", "Western IC"))

# Convert to polar-style coordinates for Taylor diagram
# x = sd_ratio * cos(acos(correlation)), y = sd_ratio * sin(acos(correlation))
taylor_df$angle <- acos(taylor_df$correlation)
taylor_df$x <- taylor_df$sd_ratio * taylor_df$correlation
taylor_df$y <- taylor_df$sd_ratio * sin(taylor_df$angle)

# Reference point at (1, 0)
ref_point <- data.frame(x = 1, y = 0, dataset_label = "ERA5-Land (ref.)")

# Draw arcs for correlation lines
cor_vals <- c(0.95, 0.96, 0.97, 0.98, 0.99, 1.0)
arc_df <- do.call(rbind, lapply(cor_vals, function(r) {
  theta <- seq(0, acos(r) * 1.5, length.out = 50)
  # extend arc to cover the range of sd_ratios
  max_r <- 1.3
  data.frame(x = max_r * cos(theta), y = max_r * sin(theta), r = r)
}))

# Draw arcs for SD ratio
sd_vals <- c(0.9, 1.0, 1.1, 1.2)
sd_arc_df <- do.call(rbind, lapply(sd_vals, function(s) {
  theta <- seq(0, pi/6, length.out = 50)
  data.frame(x = s * cos(theta), y = s * sin(theta), sd = s)
}))

p_taylor <- ggplot() +
  # SD ratio arcs (grey, dashed)
  geom_path(data = sd_arc_df, aes(x = x, y = y, group = sd),
            color = "grey80", linetype = "dashed", linewidth = 0.3) +
  # Correlation lines from origin
  geom_segment(data = data.frame(r = cor_vals),
               aes(x = 0, y = 0,
                   xend = 1.25 * cos(acos(r)),
                   yend = 1.25 * sin(acos(r))),
               color = "grey80", linewidth = 0.3) +
  # Reference point
  geom_point(data = ref_point, aes(x = x, y = y),
             shape = 8, size = 4, color = "black", stroke = 1.2) +
  # Data points
  geom_point(data = taylor_df,
             aes(x = x, y = y, color = dataset_label, shape = dataset_label),
             size = 2, alpha = 0.7) +
  facet_wrap(~ region_label, ncol = 2) +
  scale_color_manual(values = c("NARR" = "#377EB8", "MERRA2" = "#4DAF4A")) +
  scale_shape_manual(values = c(17, 15)) +
  coord_fixed(xlim = c(0.88, 1.22), ylim = c(0, 0.30)) +
  labs(x = expression("Standard deviation ratio " %*% " cos("*theta*")"),
       y = expression("Standard deviation ratio " %*% " sin("*theta*")"),
       color = "Dataset", shape = "Dataset",
       title = "Taylor diagram: temperature vs. ERA5-Land reference") +
  THEME_PUB +
  theme(legend.position = "bottom",
        strip.text = element_text(face = "bold"))

ggsave(file.path(FIG_DIR, "fig_taylor_diagram.pdf"), p_taylor,
       width = 9, height = 5, units = "in")
cat("    Saved fig_taylor_diagram.pdf\n")

cat("\nAll additional figures generated in:", FIG_DIR, "\n")
