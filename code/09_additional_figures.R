# 09_additional_figures.R
# Generate additional publication-quality figures
# Prerequisites: the CSV outputs of 03, 04, 05 and 08; for the warming-response figures, the
# outputs of 11 and the bootstrap draws of 11c; for the map, the archived shapefiles.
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
source(file.path(CODE_DIR, "functions.R"))   # map helpers

if (!requireNamespace("patchwork", quietly = TRUE)) install.packages("patchwork")
if (!requireNamespace("sf", quietly = TRUE)) install.packages("sf")
library(patchwork)
library(sf)

cat("Generating additional publication figures...\n")

# ============================================================
# Figure A: out-of-sample RMSE by BA, all 31 BAs. Panel A shows the three datasets' RMSE
# (Cleveland dot plot, grey segment spanning the three); panel B shows ERA5-Land's RMSE
# relative to NARR and to MERRA2 in percent, with a zero line, the regional values of the
# text as dashed lines, and Diebold-Mariano significance (p < 0.05, as in Table 3) as filled
# symbols. Rows are sorted within each interconnect by the ERA5-Land vs NARR difference, so
# the BAs where ERA5-Land gains most are at the top and the exceptions at the bottom.
# ============================================================
cat("  RMSE by BA: levels and ERA5-Land's percentage difference...\n")

cv_all <- read.csv(file.path(TABLE_DIR, "cv_results_all.csv"), stringsAsFactors = FALSE)
dm_all <- read.csv(file.path(TABLE_DIR, "dm_tests_all.csv"), stringsAsFactors = FALSE)
dm_all <- dm_all[dm_all$model == "weather" & dm_all$comparison %in% c("era5_vs_narr", "era5_vs_merra2"), ]

REGION_LAB <- c(east = "Eastern IC", west = "Western IC", ercot = "ERCOT")
cv_all$dataset_label <- factor(cv_all$dataset, levels = c("era5", "narr", "merra2"),
                               labels = c("ERA5-Land", "NARR", "MERRA2"))
cv_all$region_label <- factor(REGION_LAB[cv_all$region], levels = REGION_LAB)

# One row per BA: the three RMSEs, ERA5-Land's percentage differences, and their significance
w <- reshape(cv_all[, c("region", "BA", "dataset", "weather_test_RMSE")],
             idvar = c("region", "BA"), timevar = "dataset", direction = "wide")
names(w) <- sub("^weather_test_RMSE\\.", "rmse_", names(w))
w$pct_narr   <- 100 * (w$rmse_era5 / w$rmse_narr - 1)
w$pct_merra2 <- 100 * (w$rmse_era5 / w$rmse_merra2 - 1)
# Significant when the DM test rejects at 5% and its sign agrees with the plotted difference
# (loss_diff < 0: ERA5-Land's squared errors are smaller)
dm_sig <- function(cmp, pct) {
  d <- dm_all[dm_all$comparison == cmp, ]
  j <- match(paste(w$region, w$BA), paste(d$region, d$BA))
  stopifnot(!anyNA(j))
  d$p_value[j] < 0.05 & sign(d$loss_diff[j]) == sign(pct)
}
w$sig_narr   <- dm_sig("era5_vs_narr", w$pct_narr)
w$sig_merra2 <- dm_sig("era5_vs_merra2", w$pct_merra2)
cat(sprintf("    ERA5-Land lower RMSE than NARR in %d of %d BAs (DM significant in %d, NARR significant in %d); than MERRA2 in %d (significant in %d, MERRA2 in %d)\n",
            sum(w$pct_narr < 0), nrow(w), sum(w$pct_narr < 0 & w$sig_narr), sum(w$pct_narr > 0 & w$sig_narr),
            sum(w$pct_merra2 < 0), sum(w$pct_merra2 < 0 & w$sig_merra2), sum(w$pct_merra2 > 0 & w$sig_merra2)))

# Row order: within each interconnect, by the NARR difference, largest ERA5-Land advantage on top
w$region_label <- factor(REGION_LAB[w$region], levels = REGION_LAB)
w <- w[order(w$region_label, w$pct_narr), ]
w$row <- factor(paste(w$region, w$BA), levels = rev(paste(w$region, w$BA)))
ba_of_row <- function(l) sub("^[a-z]+ ", "", l)

# Regional values as in the text: ratio of the mean RMSEs
reg_mean <- do.call(rbind, lapply(split(w, w$region_label), function(d) data.frame(
  region_label = d$region_label[1],
  cmp = c("vs. NARR", "vs. MERRA2"),
  pct = 100 * c(mean(d$rmse_era5) / mean(d$rmse_narr) - 1, mean(d$rmse_era5) / mean(d$rmse_merra2) - 1))))

# Panel A: levels
lev <- cv_all
lev$row <- factor(paste(lev$region, lev$BA), levels = levels(w$row))
rng <- data.frame(row = w$row, region_label = w$region_label,
                  lo = pmin(w$rmse_era5, w$rmse_narr, w$rmse_merra2), hi = pmax(w$rmse_era5, w$rmse_narr, w$rmse_merra2))
p_lev <- ggplot(lev, aes(x = weather_test_RMSE, y = row, color = dataset_label, shape = dataset_label)) +
  geom_segment(data = rng, aes(x = lo, xend = hi, y = row, yend = row), inherit.aes = FALSE,
               color = "grey70", linewidth = 0.5) +
  geom_point(size = 2.2, alpha = 0.9) +
  facet_grid(region_label ~ ., scales = "free_y", space = "free_y", switch = "y") +
  scale_y_discrete(labels = ba_of_row) +
  scale_color_manual(values = COLORS) +
  scale_shape_manual(values = c(16, 17, 15)) +
  labs(x = "Out-of-sample log-demand RMSE", y = "Balancing authority", color = NULL, shape = NULL,
       title = "A. RMSE by dataset") +
  THEME_PUB +
  theme(legend.position = "bottom", strip.text = element_text(face = "bold"), strip.placement = "outside",
        strip.text.y.left = element_text(angle = 0), panel.grid.minor = element_blank())

# Panel B: ERA5-Land relative to each other dataset; filled = DM significant at 5%
dif <- rbind(data.frame(row = w$row, region_label = w$region_label, cmp = "vs. NARR",   pct = w$pct_narr,   sig = w$sig_narr),
             data.frame(row = w$row, region_label = w$region_label, cmp = "vs. MERRA2", pct = w$pct_merra2, sig = w$sig_merra2))
key_levels <- c("vs. NARR, significant", "vs. NARR, not significant", "vs. MERRA2, significant", "vs. MERRA2, not significant")
dif$key <- factor(paste(dif$cmp, ifelse(dif$sig, "significant", "not significant"), sep = ", "), levels = key_levels)
key_colors <- c(COLORS[["NARR"]], COLORS[["NARR"]], COLORS[["MERRA2"]], COLORS[["MERRA2"]])
p_dif <- ggplot(dif, aes(x = pct, y = row)) +
  geom_vline(xintercept = 0, color = "grey35") +
  geom_vline(data = reg_mean, aes(xintercept = pct, color = cmp), linetype = "dashed", linewidth = 0.4, show.legend = FALSE) +
  geom_point(aes(shape = key, color = cmp), size = 2.4) +
  facet_grid(region_label ~ ., scales = "free_y", space = "free_y") +
  scale_y_discrete(labels = ba_of_row) +
  scale_shape_manual(values = c(17, 2, 15, 0), drop = FALSE) +
  scale_color_manual(values = c("vs. NARR" = COLORS[["NARR"]], "vs. MERRA2" = COLORS[["MERRA2"]]), guide = "none") +
  guides(shape = guide_legend(override.aes = list(color = key_colors), nrow = 2, byrow = TRUE)) +
  labs(x = "ERA5-Land RMSE relative to the other dataset (%)", y = NULL, shape = NULL,
       title = "B. ERA5-Land's advantage (negative = lower RMSE)") +
  THEME_PUB +
  # strip.placement must match panel A's: patchwork puts the bottom axis of a plot whose strips
  # are placed outside in a different row of the combined layout than one whose strips are
  # inside, which would push panel B's x-axis 13 pt below panel A's
  theme(legend.position = "bottom", strip.text = element_text(face = "bold"), strip.text.y = element_text(angle = 0),
        strip.placement = "outside", panel.grid.minor = element_blank())

p_dot <- p_lev + p_dif + plot_layout(widths = c(1, 1))
save_fig(file.path(FIG_DIR, "fig_dotwhisker_rmse.pdf"), p_dot, width = 9, height = 7.5, units = "in")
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
  geom_text(aes(label = sprintf("%+.3f", rmse_diff)), size = 2.3) +   # sign kept when it rounds to 0
  facet_wrap(~ region_label, scales = "free_y", ncol = 2) +
  scale_fill_gradient2(low = "#2166AC", mid = "white", high = "#B2182B",
                       midpoint = 0, limits = c(-max_abs, max_abs),
                       name = expression(Delta*" RMSE")) +
  labs(x = "Season",
       y = "Balancing Authority",
       title = "ERA5-Land minus NARR: out-of-sample log-demand RMSE difference") +
  THEME_PUB +
  theme(legend.position = "right",
        strip.text = element_text(face = "bold"),
        axis.text.x = element_text(angle = 0))

save_fig(file.path(FIG_DIR, "fig_seasonal_heatmap.pdf"), p_heat,
       width = 9, height = 7, units = "in")
cat("    Saved fig_seasonal_heatmap.pdf\n")


# ============================================================
# Figure C: Spline robustness heatmap
# ============================================================
cat("  Spline robustness heatmap...\n")

spline_df <- fread(file.path(TABLE_DIR, "robustness_spline_df.csv"))
# One cell per df combination: mean ERA5-Land - NARR difference over the Eastern BAs, and
# the number of BAs in which it is positive
spline_sum <- spline_df[, .(mean_diff = mean(diff_era5_narr), n_pos = sum(diff_era5_narr > 0), n = .N),
                        by = .(hour_df, yhour_df)]

p_spline <- ggplot(spline_sum,
                   aes(x = factor(yhour_df), y = factor(hour_df),
                       fill = mean_diff)) +
  geom_tile(color = "white", linewidth = 0.5) +
  geom_text(aes(label = sprintf("%+.4f\n%d/%d", mean_diff, n_pos, n)), size = 2.9, lineheight = 0.9) +
  # every mean difference is positive, so a sequential scale over the observed range shows
  # where the advantage is larger (a diverging scale centred at zero made all cells one green)
  scale_fill_gradient(low = "#E5F5E0", high = "#1A9850", name = expression(Delta*R^2)) +
  labs(x = "Hour-of-year spline df",
       y = "Hour-of-day spline df",
       title = expression("ERA5-Land minus NARR: in-sample adjusted " * R^2 * ", 15 Eastern BAs")) +
  THEME_PUB +
  theme(legend.position = "right")

save_fig(file.path(FIG_DIR, "fig_spline_robustness.pdf"), p_spline,
       width = 6, height = 5, units = "in")
cat("    Saved fig_spline_robustness.pdf\n")


# ============================================================
# Figures D and E need the outputs of 11 and the bootstrap draws of 11c, which run after this
# script in run_all.sh. Without them the two figures are skipped and made when the script is
# run again (run_all.sh all runs it again after 11d).
# ============================================================
PERTURB_FILES <- c(file.path(TABLE_DIR, c("perturbation_sensitivity.csv", "perturbation_paired.csv")),
                   file.path(OUT_DIR, "intermediate", "perturbation_bootstrap_draws.RDS"))
HAVE_PERTURB <- all(file.exists(PERTURB_FILES))
if (!HAVE_PERTURB) cat("  Warming-response figures skipped: run 11 and 11c first, then this script again\n")
if (HAVE_PERTURB) {
  # ============================================================
  # Figure D: Model-implied warming responses by BA (appendix), in the layout of Figure A.
  # Panel A: the three products' summer responses to +1°C. Panels B and C: ERA5-Land's response
  # minus the other product's, summer and peak hours, with the regional equal-BA means of
  # perturbation_paired.csv as dashed lines and filled symbols where the BA's 95% percentile
  # interval over the weekly-block bootstrap draws of 11c excludes zero. Rows are sorted within
  # each interconnect by the summer ERA5-Land minus NARR difference.
  # ============================================================
  cat("  Warming responses by BA...\n")

  sens   <- fread(file.path(TABLE_DIR, "perturbation_sensitivity.csv"))[delta_T == 1]
  paired <- fread(file.path(TABLE_DIR, "perturbation_paired.csv"))
  draws  <- readRDS(file.path(OUT_DIR, "intermediate", "perturbation_bootstrap_draws.RDS"))
  draws  <- draws[block_weeks == 1 & delta_T == 1]
  stopifnot(nrow(sens) == 93, uniqueN(draws$draw) == 300, nrow(draws) == 93 * 300)

  DIFF_VARS <- c("d_narr_summer", "d_merra2_summer", "d_narr_peak", "d_merra2_peak")
  add_diffs <- function(d) d[, `:=`(d_narr_summer   = pct_summer_era5 - pct_summer_narr,
                                   d_merra2_summer = pct_summer_era5 - pct_summer_merra2,
                                   d_narr_peak     = pct_peak_era5 - pct_peak_narr,
                                   d_merra2_peak   = pct_peak_era5 - pct_peak_merra2)]
  resp  <- add_diffs(dcast(sens, region + BA ~ dataset, value.var = c("pct_summer", "pct_peak")))
  rdraw <- add_diffs(dcast(draws, region + sf_id + draw ~ product, value.var = c("pct_summer", "pct_peak")))

  # BA-level percentile intervals of the differences
  ci <- melt(rdraw, id.vars = c("region", "sf_id", "draw"), measure.vars = DIFF_VARS,
             variable.name = "variable", value.name = "d")[
    , .(lo = quantile(d, 0.025), hi = quantile(d, 0.975)), by = .(region, BA = sf_id, variable)]
  ci[, excludes_zero := lo > 0 | hi < 0]
  stopifnot(nrow(ci) == 31 * 4)

  rdif <- melt(resp, id.vars = c("region", "BA"), measure.vars = DIFF_VARS, variable.name = "variable", value.name = "diff")
  rdif <- merge(rdif, ci, by = c("region", "BA", "variable"))
  rdif[, cmp := ifelse(grepl("narr", variable), "vs. NARR", "vs. MERRA2")]
  rdif[, window := ifelse(grepl("summer", variable), "summer", "peak")]
  # The regional means of perturbation_paired.csv are the equal-BA means of these differences
  rmean <- rbind(paired[, .(region, window = ifelse(metric == "pct_summer", "summer", "peak"), cmp = "vs. NARR",   diff = era5_minus_narr)],
                 paired[, .(region, window = ifelse(metric == "pct_summer", "summer", "peak"), cmp = "vs. MERRA2", diff = era5_minus_merra2)])
  chk <- merge(rmean, rdif[, .(ba_mean = mean(diff)), by = .(region, window, cmp)], by = c("region", "window", "cmp"))
  stopifnot(nrow(chk) == 12, max(abs(chk$diff - chk$ba_mean)) < 1e-9)

  # Save the BA-level differences and intervals (the source of the "28 of 31" and "31 of 31"
  # counts in Section 4.3 and of the filled symbols of the figure)
  fwrite(rdif[order(region, BA, window, cmp),
              .(region, BA, window, comparison = cmp, era5_minus_other_pp = diff,
                ci_lo = lo, ci_hi = hi, excludes_zero)],
         file.path(TABLE_DIR, "perturbation_ba_intervals.csv"))

  cat("    ERA5-Land's response minus the other product's, by window and region (count of BAs):\n")
  print(rdif[, .(above = sum(diff > 0), above_excl0 = sum(diff > 0 & excludes_zero),
                 below = sum(diff < 0), below_excl0 = sum(diff < 0 & excludes_zero)),
             by = .(window, cmp, region)][order(window, cmp, region)])
  print(rdif[, .(above = sum(diff > 0), above_excl0 = sum(diff > 0 & excludes_zero),
                 below = sum(diff < 0), below_excl0 = sum(diff < 0 & excludes_zero)), by = .(window, cmp)])

  # Row order and labels
  REG_RESP <- c(east = "East", west = "West", ercot = "ERCOT")
  ord <- resp[order(factor(region, levels = names(REG_RESP)), -d_narr_summer)]
  row_levels <- rev(paste(ord$region, ord$BA))
  resp[, row := factor(paste(region, BA), levels = row_levels)]
  rdif[, row := factor(paste(region, BA), levels = row_levels)]
  resp[, region := factor(REG_RESP[region], levels = REG_RESP)]
  rdif[, region := factor(REG_RESP[region], levels = REG_RESP)]
  rmean[, region := factor(REG_RESP[region], levels = REG_RESP)]
  KEY_RESP <- c("vs. NARR, interval excludes zero", "vs. NARR, interval covers zero",
                "vs. MERRA2, interval excludes zero", "vs. MERRA2, interval covers zero")
  rdif[, key := factor(paste(cmp, ifelse(excludes_zero, "interval excludes zero", "interval covers zero"), sep = ", "), levels = KEY_RESP)]

  # Panel A: the three products' summer responses
  rlev <- melt(resp, id.vars = c("region", "BA", "row"), measure.vars = c("pct_summer_era5", "pct_summer_narr", "pct_summer_merra2"),
               variable.name = "dataset", value.name = "pct")
  rlev[, dataset := factor(sub("^pct_summer_", "", dataset), levels = c("era5", "narr", "merra2"), labels = c("ERA5-Land", "NARR", "MERRA2"))]
  rrng <- resp[, .(row, region, lo = pmin(pct_summer_era5, pct_summer_narr, pct_summer_merra2),
                   hi = pmax(pct_summer_era5, pct_summer_narr, pct_summer_merra2))]
  # strip.placement is "outside" in every panel: patchwork puts the bottom axis of a plot with
  # outside strips in a different row of the combined layout than one with inside strips
  p_resp_lev <- ggplot(rlev, aes(x = pct, y = row, color = dataset, shape = dataset)) +
    geom_vline(xintercept = 0, color = "grey35") +
    geom_segment(data = rrng, aes(x = lo, xend = hi, y = row, yend = row), inherit.aes = FALSE, color = "grey70", linewidth = 0.5) +
    geom_point(size = 2.2, alpha = 0.9) +
    facet_grid(region ~ ., scales = "free_y", space = "free_y", switch = "y") +
    scale_y_discrete(labels = ba_of_row) +
    scale_color_manual(values = COLORS) +
    scale_shape_manual(values = c(16, 17, 15)) +
    labs(x = "Change in summer demand (%)", y = "Balancing authority", color = NULL, shape = NULL,
         title = "A. Summer response to +1°C") +
    THEME_PUB +
    theme(legend.position = "bottom", strip.text = element_text(face = "bold"), strip.placement = "outside",
          strip.text.y.left = element_text(angle = 0), panel.grid.minor = element_blank())

  # Panels B and C: ERA5-Land minus the other product; one shape legend, taken from panel C
  resp_panel <- function(win, title, strips) {
    p <- ggplot(rdif[window == win], aes(x = diff, y = row)) +
      geom_vline(xintercept = 0, color = "grey35") +
      geom_vline(data = rmean[window == win], aes(xintercept = diff, color = cmp), linetype = "dashed", linewidth = 0.4, show.legend = FALSE) +
      geom_point(aes(shape = key, color = cmp), size = 2.4) +
      facet_grid(region ~ ., scales = "free_y", space = "free_y") +
      scale_y_discrete(labels = ba_of_row) +
      scale_shape_manual(values = c(17, 2, 15, 0), drop = FALSE) +
      scale_color_manual(values = c("vs. NARR" = COLORS[["NARR"]], "vs. MERRA2" = COLORS[["MERRA2"]]), guide = "none") +
      guides(shape = guide_legend(override.aes = list(color = key_colors), nrow = 2, byrow = TRUE)) +
      labs(x = "ERA5-Land minus other product (pp)", y = NULL, shape = NULL, title = title) +
      THEME_PUB +
      theme(legend.position = "bottom", strip.text = element_text(face = "bold"), strip.text.y = element_text(angle = 0),
            strip.placement = "outside", panel.grid.minor = element_blank())
    if (!strips) p <- p + theme(strip.text.y = element_blank())
    p
  }
  p_resp_b <- resp_panel("summer", "B. Summer difference", strips = FALSE) + guides(shape = "none")
  p_resp_c <- resp_panel("peak", "C. Peak-hour difference", strips = TRUE)
  p_resp <- p_resp_lev + p_resp_b + p_resp_c + plot_layout(widths = c(1.15, 1, 1), guides = "collect") &
    theme(legend.position = "bottom")
  save_fig(file.path(FIG_DIR, "fig_perturbation_ba.pdf"), p_resp, width = 10, height = 7.5, units = "in")
  cat("    Saved fig_perturbation_ba.pdf\n")


  # ============================================================
  # Figure E: the summer differences of Figure D on the map of the consolidated BA regions
  # (display geometry of 07b_ba_map.R; ERCOT is one region, sf_id 1)
  # ============================================================
  cat("  Map of the summer response differences...\n")

  ba_sf <- do.call(rbind, lapply(c("east", "west", "ercot"), function(r) {
    s <- simplify_for_display(read_lcc(SHAPE_FILES[[r]]))
    if (r == "ercot") { stopifnot(nrow(s) == 1); s$ID <- 1L }
    s$region <- r
    s[, c("ID", "region")]
  }))
  stopifnot(nrow(ba_sf) == 31)
  CMP_LEVELS <- c("ERA5-Land minus NARR", "ERA5-Land minus MERRA2")
  sdiff <- dcast(sens, region + BA ~ dataset, value.var = "pct_summer")[
    , .(region, ID = BA, `ERA5-Land minus NARR` = era5 - narr, `ERA5-Land minus MERRA2` = era5 - merra2)]
  map_sf <- merge(ba_sf, sdiff, by = c("region", "ID"))
  stopifnot(nrow(map_sf) == 31)
  one_cmp <- function(col) { x <- map_sf[, c("region", "ID", col)]; names(x)[3] <- "diff"; x$cmp <- col; x }
  map_long <- rbind(one_cmp(CMP_LEVELS[1]), one_cmp(CMP_LEVELS[2]))
  map_long$cmp <- factor(map_long$cmp, levels = CMP_LEVELS)
  lim <- max(abs(map_long$diff))
  p_map <- ggplot(map_long) +
    geom_sf(aes(fill = diff), color = "grey30", linewidth = 0.15) +
    facet_wrap(~ cmp, ncol = 2) +
    scale_fill_gradient2(low = "#2166AC", mid = "white", high = "#B2182B", midpoint = 0, limits = c(-lim, lim),
                         name = "Summer response to +1°C,\nERA5-Land minus the other product\n(percentage points)") +
    THEME_PUB +
    theme(axis.text = element_blank(), axis.ticks = element_blank(), axis.title = element_blank(),
          panel.grid = element_blank(), strip.text = element_text(face = "bold"),
          legend.position = "bottom", legend.key.width = unit(1.6, "cm"))
  f_map <- file.path(FIG_DIR, "fig_perturbation_map.pdf")
  save_fig(f_map, p_map, width = 9, height = 4.6, units = "in")
  cat(sprintf("    Saved fig_perturbation_map.pdf (%.0f KB)\n", file.size(f_map) / 1024))
}

cat("\nAll additional figures generated in:", FIG_DIR, "\n")
