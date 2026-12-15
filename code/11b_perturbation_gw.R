# 11b_perturbation_gw.R
# Model-implied warming responses in gigawatts, on the observed demand of the analysis sample.
#
# Script 11 reports each BA's response to a +1 / +2 degC perturbation as a percentage change in
# predicted demand. This script puts the responses on an observed-demand baseline in two ways.
#
# A. Non-coincident (as in the first version of this script): each BA's percentage response is
#    applied to the BA's observed mean demand in the same hours, its peak hours (top 1% of observed
#    demand, as in script 11) and its summer hours, and summed over the BAs of a region. The sum is
#    non-coincident, because each BA is evaluated in its own peak hours.
# B. Coincident: the hourly warming factor of each BA, exp(b_C dCDH_t + b_H dHDH_t) with the fitted
#    coefficients of script 11 and the BA-hour degree-hour changes of its intermediate, multiplies
#    the BA's observed demand in that hour; the BAs of a region are added at the same UTC hour over
#    the hours that all of them cover. Reported per year and averaged over the three years: the
#    change in regional demand during the region's observed peak window (the top 1% of hours of
#    the observed regional sum) and the change in the regional maximum (the maximum of the warmed
#    series minus the maximum of the observed series).
# Both are model-implied sensitivities under fixed coefficients, not forecasts of capacity needs.
# The cross-product differences in peak demand are also expressed as an illustrative
# capacity-payment equivalent at an assumed price; that is neither a capital cost nor a welfare loss.
#
# Prerequisites: 01b and 11 (reads tables/perturbation_sensitivity.csv and the perturbation
# intermediate, from output/intermediate/ or the archived copy in data/perturbation/).
# Outputs: tables/perturbation_gw.csv (A), tables/perturbation_coincident.csv (B),
#          tables/table_perturbation_gw.tex.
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
# year cleared at $269.92 per MW-day of unforced capacity, i.e. $98.5 per kW-year, and the
# auction for 2026/2027 at its administrative cap of $329.17 per MW-day, i.e. $120.1 per kW-year
# (PJM, 2026/2027 Base Residual Auction Report, Table 1). A capacity payment is neither the
# capital cost of new plant nor a welfare loss, and the conversion from demand to accredited
# capacity needs a reliability rule; the price is used only to indicate scale.
CAPACITY_PRICE <- 100
SUMMER_HOURS   <- 92 * 24   # June-August
REGIONS  <- c("east", "west", "ercot")
PRODUCTS <- c("era5", "narr", "merra2")
LABEL    <- c(era5 = "ERA5-Land", narr = "NARR", merra2 = "MERRA2")
SF_MAP   <- c(east = "e.15", west = "w.15", ercot = "m.t")

ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))
sens <- fread(file.path(TABLE_DIR, "perturbation_sensitivity.csv"))
stopifnot(nrow(sens) == 31 * 3 * 2, !anyNA(sens[, .(pct_peak, pct_summer, coef_cdh, coef_hdh)]))

# ============================================================
# A. Non-coincident: percentage responses applied to each BA's observed demand in its own hours
# ============================================================
obs <- rbindlist(lapply(REGIONS, function(reg)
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
gw[, `:=`(peak_add_minus_narr_gw = peak_add_gw - peak_add_gw[dataset == "narr"],
          peak_spread_gw = max(peak_add_gw) - min(peak_add_gw),
          summer_add_minus_narr_twh = summer_add_twh - summer_add_twh[dataset == "narr"],
          summer_spread_twh = max(summer_add_twh) - min(summer_add_twh)), by = .(region, delta_T)]
gw[, `:=`(capacity_price_usd_per_kw_year = CAPACITY_PRICE,
          peak_add_minus_narr_musd_per_year = peak_add_minus_narr_gw * CAPACITY_PRICE,
          peak_spread_musd_per_year = peak_spread_gw * CAPACITY_PRICE)]
gw[, dataset := factor(dataset, levels = PRODUCTS)]
gw[, region := factor(region, levels = REGIONS)]
setorder(gw, delta_T, region, dataset)
fwrite(gw, file.path(TABLE_DIR, "perturbation_gw.csv"))

# ============================================================
# B. Coincident: hourly warming factors on observed demand, BAs added at the same UTC hour
# ============================================================
INT_FILE <- perturbation_intermediate()
cat(sprintf("Perturbation intermediate: %s\n", INT_FILE))
recon <- readRDS(INT_FILE)
coefs <- unique(sens[, .(region, BA, dataset, coef_cdh, coef_hdh)])
stopifnot(nrow(coefs) == 93)

# Hourly observed demand and warmed demand of every BA (long table: region, BA, product, delta_T, hour)
hourly <- rbindlist(lapply(REGIONS, function(reg) rbindlist(lapply(PRODUCTS, function(p) {
  rec <- recon[dataset == p & sf == SF_MAP[[reg]]]
  rbindlist(lapply(sort(unique(ALL_DATA[[reg]][[p]]$sf_id)), function(sid) {
    d <- ALL_DATA[[reg]][[p]][sf_id == sid, .(date_time, demand)]
    r <- rec[ID == sid, .(date_time, cdh_18, hdh_18, cdh_17, hdh_17, cdh_16, hdh_16)]
    m <- merge(d, r, by = "date_time")
    stopifnot(nrow(m) == nrow(d))
    b <- coefs[region == reg & BA == sid & dataset == p]
    rbindlist(lapply(c(1, 2), function(k) {
      th <- 18 - k
      f <- exp(b$coef_cdh * (m[[paste0("cdh_", th)]] - m$cdh_18) + b$coef_hdh * (m[[paste0("hdh_", th)]] - m$hdh_18))
      data.table(region = reg, BA = as.integer(sid), dataset = p, delta_T = k, date_time = m$date_time,
                 demand = m$demand, warmed = m$demand * f)
    }))
  }))
}))))

# Hours covered by every BA of the region (identical across products, as the samples are aligned)
coverage <- hourly[delta_T == 1 & dataset == "era5", .(n_ba = uniqueN(BA)), by = .(region, date_time)]
coverage <- merge(coverage, hourly[delta_T == 1 & dataset == "era5", .(n_region = uniqueN(BA)), by = region], by = "region")
common <- coverage[n_ba == n_region, .(region, date_time)]
regional <- hourly[common, on = c("region", "date_time"), nomatch = 0][
  , .(demand_gw = sum(demand) / 1000, warmed_gw = sum(warmed) / 1000), by = .(region, dataset, delta_T, date_time)]
regional[, year := as.integer(format(date_time, "%Y", tz = "UTC"))]
# Observed regional peak window: top 1% of hours of the observed regional sum within each year
regional[, peak_window := demand_gw >= quantile(demand_gw, 0.99), by = .(region, year)]
coinc_year <- regional[, .(hours = .N, obs_peak_window_gw = mean(demand_gw[peak_window]),
                           add_peak_window_gw = mean(warmed_gw[peak_window] - demand_gw[peak_window]),
                           obs_max_gw = max(demand_gw), warmed_max_gw = max(warmed_gw)),
                       by = .(region, dataset, delta_T, year)]
coinc_year[, `:=`(add_max_gw = warmed_max_gw - obs_max_gw, add_peak_window_pct = 100 * add_peak_window_gw / obs_peak_window_gw)]
coinc_mean <- coinc_year[, .(year = "mean of years", hours = sum(hours), obs_peak_window_gw = mean(obs_peak_window_gw),
                             add_peak_window_gw = mean(add_peak_window_gw), obs_max_gw = mean(obs_max_gw),
                             warmed_max_gw = mean(warmed_max_gw), add_max_gw = mean(add_max_gw),
                             add_peak_window_pct = mean(add_peak_window_pct)), by = .(region, dataset, delta_T)]
coinc <- rbind(coinc_year[, year := as.character(year)], coinc_mean)
coinc[, `:=`(add_peak_window_minus_narr_gw = add_peak_window_gw - add_peak_window_gw[dataset == "narr"],
             add_max_minus_narr_gw = add_max_gw - add_max_gw[dataset == "narr"]), by = .(region, delta_T, year)]
coinc[, dataset := factor(dataset, levels = PRODUCTS)]
coinc[, region := factor(region, levels = REGIONS)]
setorder(coinc, delta_T, region, year, dataset)
fwrite(coinc, file.path(TABLE_DIR, "perturbation_coincident.csv"))

# ============================================================
# Table: +2 degC increases in peak demand, non-coincident and coincident, by product
# ============================================================
num <- function(x, d = 1) formatC(x, format = "f", digits = d)
rows <- rbindlist(lapply(REGIONS, function(reg) rbindlist(lapply(PRODUCTS, function(p) {
  a <- gw[region == reg & dataset == p & delta_T == 2]
  b <- coinc[region == reg & dataset == p & delta_T == 2 & year == "mean of years"]
  data.table(region = reg, dataset = p, nonc_base = a$peak_gw, nonc_add = a$peak_add_gw,
             pw_base = b$obs_peak_window_gw, pw_add = b$add_peak_window_gw, max_base = b$obs_max_gw, max_add = b$add_max_gw)
}))))
REG_LABEL <- c(east = "East", west = "West", ercot = "ERCOT")
tex <- c("\\begin{table}[htbp]", "\\centering",
  paste0("\\caption{Model-implied increase in peak demand under a uniform $+2^\\circ$C perturbation, in GW, on the observed demand of ",
         "2016--2018. Non-coincident: each BA's percentage response (Table~\\ref{tab:perturbation}) applied to its observed mean demand ",
         "in its own peak hours (top 1\\% of hours) and summed over the region's BAs. Coincident: each BA's hourly warming factor applied ",
         "to its observed demand, the BAs added at the same UTC hour over the hours they all cover; the peak window is the top 1\\% of ",
         "hours of the observed regional sum within each year, and the maximum is the regional maximum of each year; both are averaged ",
         "over the three years. The observed columns give the level that the increases refer to. All figures are sensitivities ",
         "under fixed coefficients, not forecasts of capacity requirements.}"),
  "\\label{tab:perturbation_gw}", "\\footnotesize", "\\setlength{\\tabcolsep}{4.5pt}", "\\begin{tabular}{llrrrrrr}", "\\toprule",
  " & & \\multicolumn{2}{c}{Non-coincident peak hours} & \\multicolumn{2}{c}{Coincident peak window} & \\multicolumn{2}{c}{Coincident maximum} \\\\",
  "\\cmidrule(lr){3-4} \\cmidrule(lr){5-6} \\cmidrule(lr){7-8}",
  "Region & Dataset & Observed & Increase & Observed & Increase & Observed & Increase \\\\", "\\midrule")
for (reg in REGIONS) for (p in PRODUCTS) {
  r <- rows[region == reg & dataset == p]
  tex <- c(tex, sprintf("%s & %s & %s & %s & %s & %s & %s & %s \\\\", if (p == "era5") REG_LABEL[[reg]] else "", LABEL[[p]],
                        num(r$nonc_base), num(r$nonc_add), num(r$pw_base), num(r$pw_add), num(r$max_base), num(r$max_add)))
}
tex <- c(tex, "\\bottomrule", "\\end{tabular}", "\\end{table}")
writeLines(tex, file.path(TABLE_DIR, "table_perturbation_gw.tex"))

# ============================================================
# Console summary
# ============================================================
cat("\n=== A. Non-coincident: observed demand x percentage response of script 11 ===\n")
print(gw[, .(delta_T, region, dataset, peak_gw = round(peak_gw, 1), peak_add_gw = round(peak_add_gw, 2),
             minus_narr_gw = round(peak_add_minus_narr_gw, 2), spread_gw = round(peak_spread_gw, 2),
             minus_narr_musd = round(peak_add_minus_narr_musd_per_year), summer_add_twh = round(summer_add_twh, 2),
             summer_minus_narr_twh = round(summer_add_minus_narr_twh, 2))])
cat("\n=== B. Coincident: regional sums at the same UTC hour (GW), mean of years ===\n")
print(coinc[year == "mean of years", .(delta_T, region, dataset, hours, obs_peak_window_gw = round(obs_peak_window_gw, 1),
             add_peak_window_gw = round(add_peak_window_gw, 2), pct = round(add_peak_window_pct, 2),
             minus_narr_gw = round(add_peak_window_minus_narr_gw, 2), obs_max_gw = round(obs_max_gw, 1),
             add_max_gw = round(add_max_gw, 2), max_minus_narr_gw = round(add_max_minus_narr_gw, 2))])
cat("\n=== B. Coincident by year, +2 degC, ERA5-Land minus NARR (GW) ===\n")
print(dcast(coinc[delta_T == 2 & dataset == "era5", .(region, year, pw = round(add_peak_window_minus_narr_gw, 2),
                                                      mx = round(add_max_minus_narr_gw, 2))], region ~ year, value.var = c("pw", "mx")))
cat("\n=== Numbers quoted in the paper (+2 degC) ===\n")
for (reg in REGIONS) {
  g <- gw[delta_T == 2 & region == reg]; cc <- coinc[delta_T == 2 & region == reg & year == "mean of years"]
  v <- function(x, ds, col) x[dataset == ds][[col]]
  cat(sprintf("  %-5s non-coincident %.0f GW: +%.1f / +%.1f / +%.1f GW (ERA5-Land / NARR / MERRA2), ERA5-Land minus NARR %+.1f GW (%+.0f $ million per year at $%d per kW-year)\n",
              toupper(reg), g$peak_gw[1], v(g, "era5", "peak_add_gw"), v(g, "narr", "peak_add_gw"), v(g, "merra2", "peak_add_gw"),
              v(g, "era5", "peak_add_minus_narr_gw"), v(g, "era5", "peak_add_minus_narr_musd_per_year"), CAPACITY_PRICE))
  cat(sprintf("  %-5s coincident peak window %.0f GW: +%.1f / +%.1f / +%.1f GW, ERA5-Land minus NARR %+.1f GW; regional maximum %.0f GW: +%.1f / +%.1f / +%.1f GW, difference %+.1f GW\n",
              toupper(reg), cc$obs_peak_window_gw[1], v(cc, "era5", "add_peak_window_gw"), v(cc, "narr", "add_peak_window_gw"), v(cc, "merra2", "add_peak_window_gw"),
              v(cc, "era5", "add_peak_window_minus_narr_gw"), cc$obs_max_gw[1], v(cc, "era5", "add_max_gw"), v(cc, "narr", "add_max_gw"),
              v(cc, "merra2", "add_max_gw"), v(cc, "era5", "add_max_minus_narr_gw")))
}
cat("\nGigawatt illustration complete. Saved perturbation_gw.csv, perturbation_coincident.csv and table_perturbation_gw.tex\n")
