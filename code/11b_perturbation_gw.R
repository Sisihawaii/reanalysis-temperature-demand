# 11b_perturbation_gw.R
# Model-implied warming responses in gigawatts: an illustration of scale.
#
# Script 11 reports each BA's response to a +1 / +2 degC perturbation as a percentage change in
# predicted demand. Here each percentage is applied to the BA's observed mean demand in the same
# hours: its peak hours (top 1% of observed demand, as in script 11) and its summer hours
# (June-August, local time). Summing over the BAs of a region gives the model-implied increase
# in GW under each product's model. For peak hours the sum is non-coincident: each BA is
# evaluated in its own peak hours, so the regional figure exceeds a coincident system peak.
# The cross-product differences in peak demand are also valued at an illustrative capacity price.
#
# Prerequisites: 01b and 11. Reads only output/all_data_aligned.RDS and the tracked
# tables/perturbation_sensitivity.csv, so it needs neither the cell-level files nor data/era5land/.
# Output: tables/perturbation_gw.csv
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
options(width = 200)

# Illustrative capacity price, $ per kW-year. PJM's capacity auction for the 2025/2026 delivery
# year cleared at $269.92 per MW-day, i.e. $98.5 per kW-year, and the auction for 2026/2027 at
# $329.17 per MW-day, i.e. $120.1 per kW-year (PJM, 2026/2027 Base Residual Auction Report, Table 1).
CAPACITY_PRICE <- 100
SUMMER_HOURS   <- 92 * 24   # June-August

ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))
sens <- fread(file.path(TABLE_DIR, "perturbation_sensitivity.csv"))
stopifnot(nrow(sens) == 31 * 3 * 2, !anyNA(sens[, .(pct_peak, pct_summer)]))

# Observed mean demand per BA in the windows of script 11 (demand is identical across products)
obs <- rbindlist(lapply(names(ALL_DATA), function(reg)
  ALL_DATA[[reg]]$era5[, .(region = reg, mean_mw = mean(demand), summer_mw = mean(demand[month %in% 6:8]),
                           peak_mw = mean(demand[demand >= quantile(demand, 0.99)]),
                           peak_hours = sum(demand >= quantile(demand, 0.99))), by = .(BA = as.integer(sf_id))]))
stopifnot(nrow(obs) == 31)

x <- merge(sens[, .(region, BA, dataset, delta_T, pct_peak, pct_summer)], obs, by = c("region", "BA"))
stopifnot(nrow(x) == nrow(sens))
gw <- x[, .(n_ba = .N, peak_gw = sum(peak_mw) / 1000, peak_add_gw = sum(peak_mw * pct_peak / 100) / 1000,
            summer_gw = sum(summer_mw) / 1000, summer_add_gw = sum(summer_mw * pct_summer / 100) / 1000),
        by = .(region, delta_T, dataset)]
gw[, `:=`(peak_add_pct = 100 * peak_add_gw / peak_gw, summer_add_pct = 100 * summer_add_gw / summer_gw,
          summer_add_twh = summer_add_gw * SUMMER_HOURS / 1000)]
# Differences from the NARR-based model and across the three products
gw[, `:=`(peak_add_minus_narr_gw = peak_add_gw - peak_add_gw[dataset == "narr"],
          peak_spread_gw = max(peak_add_gw) - min(peak_add_gw),
          summer_add_minus_narr_twh = summer_add_twh - summer_add_twh[dataset == "narr"],
          summer_spread_twh = max(summer_add_twh) - min(summer_add_twh)), by = .(region, delta_T)]
# Value of the peak difference at CAPACITY_PRICE: GW x 1e6 kW x $/kW-year, in $ million per year
gw[, `:=`(capacity_price_usd_per_kw_year = CAPACITY_PRICE,
          peak_add_minus_narr_musd_per_year = peak_add_minus_narr_gw * CAPACITY_PRICE,
          peak_spread_musd_per_year = peak_spread_gw * CAPACITY_PRICE)]
gw[, dataset := factor(dataset, levels = c("era5", "narr", "merra2"))]
gw[, region := factor(region, levels = c("east", "west", "ercot"))]
setorder(gw, delta_T, region, dataset)
fwrite(gw, file.path(TABLE_DIR, "perturbation_gw.csv"))

cat("\n=== Model-implied increase in demand, GW (observed demand x percentage response of script 11) ===\n")
print(gw[, .(delta_T, region, dataset, n_ba, peak_gw = round(peak_gw, 1), peak_add_gw = round(peak_add_gw, 2),
             peak_add_pct = round(peak_add_pct, 2), minus_narr_gw = round(peak_add_minus_narr_gw, 2),
             spread_gw = round(peak_spread_gw, 2), minus_narr_musd = round(peak_add_minus_narr_musd_per_year),
             summer_gw = round(summer_gw, 1), summer_add_gw = round(summer_add_gw, 2),
             summer_add_twh = round(summer_add_twh, 2), summer_minus_narr_twh = round(summer_add_minus_narr_twh, 2))])

cat("\n=== Numbers quoted in the paper ===\n")
for (dT in c(1, 2)) for (reg in c("east", "west", "ercot")) {
  g <- gw[delta_T == dT & region == reg]
  v <- function(ds, col) g[dataset == ds][[col]]
  cat(sprintf("  +%d degC %-5s observed peak-hour demand %.0f GW; increase ERA5-Land %.1f, NARR %.1f, MERRA2 %.1f GW; ERA5-Land minus NARR %+.1f GW (%+.0f $ million per year at $%d per kW-year)\n",
              dT, toupper(reg), g$peak_gw[1], v("era5", "peak_add_gw"), v("narr", "peak_add_gw"), v("merra2", "peak_add_gw"),
              v("era5", "peak_add_minus_narr_gw"), v("era5", "peak_add_minus_narr_musd_per_year"), CAPACITY_PRICE))
}
tot <- gw[, .(peak_gw = sum(peak_gw), peak_add_gw = sum(peak_add_gw), summer_add_twh = sum(summer_add_twh)), by = .(delta_T, dataset)]
cat("\n  All 31 BAs:\n"); print(tot[, lapply(.SD, function(v) if (is.numeric(v)) round(v, 1) else v)])
cat("\nGigawatt illustration complete. Saved tables/perturbation_gw.csv\n")
