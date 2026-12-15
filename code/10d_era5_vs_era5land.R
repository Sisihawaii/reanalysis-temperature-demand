# 10d_era5_vs_era5land.R
# ERA5 (the 31 km atmospheric reanalysis, delivered on a 0.25 degree grid) against ERA5-Land
# (its 9 km offline land-surface rerun) as inputs to the demand model.
#
# ERA5 and ERA5-Land share the atmospheric model, the observations and the assimilation; they
# differ in the land-surface rerun at 9 km with an elevation correction. If ERA5 predicts demand
# about as well as ERA5-Land, the ERA5-Land advantage over NARR and MERRA2 comes from the ERA5
# system; if ERA5-Land is clearly better than ERA5, the 9 km land downscaling adds information
# that even block-averaging does not remove.
#
# ERA5 hourly 2 m temperature (reanalysis-era5-single-levels, 10d_download_era5_0p25.py) is
# processed with the ERA5-Land code of code/later_period/3_build_weather.R: population weights
# built on the NetCDF grid from the SEDAC counts (summed over 32 x 32 blocks, interpolated
# bilinearly, times the share of each cell inside the region), BA series for 2016-2018, then the
# Weather Model on the hours of the aligned sample, leave-one-year-out cross-validation and
# Diebold-Mariano tests with weekly blocks against ERA5-Land, NARR and MERRA2 (scripts 03, 04).
#
# Inputs: the 36 monthly files data/era5_0p25/era5_t2m_YYYY_MM.nc (CH3_ERA5_0P25_DIR) if present,
# from which the BA series is built and saved to data/ba_inputs/weather_era5_0p25.RDS (Zenodo
# archive); otherwise the archived BA series is read. When both exist they must agree.
# Also output/all_data_aligned.RDS (01b), cv_results_all.csv (03), coarsening_experiment_full.csv (10b).
# Writes output/tables/era5_0p25_by_ba.csv, era5_0p25_summary.csv, table_era5_vs_era5land.tex.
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
library(ncdf4); library(terra); library(sf)

ERA5_DIR <- Sys.getenv("CH3_ERA5_0P25_DIR", unset = file.path(DATA_DIR, "era5_0p25"))
ARCHIVED <- file.path(BA_INPUT_DIR, "weather_era5_0p25.RDS")
SF_MAP <- c(east = "e.15", west = "w.15", ercot = "m.t")
nc_files <- sort(list.files(ERA5_DIR, pattern = "^era5_t2m_\\d{4}_\\d{2}\\.nc$", full.names = TRUE))
cat(sprintf("%d monthly ERA5 files in %s; archived BA series %s\n", length(nc_files), ERA5_DIR,
            if (file.exists(ARCHIVED)) "present" else "absent"))
stopifnot(length(nc_files) == 36 || file.exists(ARCHIVED))

# --- Functions of code/later_period/3_build_weather.R (ERA5-Land path) ---
normalize_ercot_id <- function(pop_dt) { pop_dt[, ID := as.integer(ID)]; pop_dt[sf == "m.t", ID := 1L]; pop_dt }
weight_to_ba <- function(pop, cells, hourly, times, rescale = FALSE) {
  out <- rbindlist(lapply(split(pop, by = c("sf", "ID"), drop = TRUE), function(p) {
    h <- hourly[match(p$cell, cells), , drop = FALSE]
    w <- p$w
    if (rescale) {
      ok <- !is.na(h[, 1]); stopifnot(!anyNA(h[ok, ]))
      w <- w[ok] / sum(w[ok]); h <- h[ok, , drop = FALSE]
    }
    stopifnot(!anyNA(h))
    data.table(region = names(SF_MAP)[match(p$sf[1], SF_MAP)], sf_id = as.integer(p$ID[1]), date_time = times,
               temp = as.vector(crossprod(w, h)),
               cdh_18 = as.vector(crossprod(w, pmax(h - 18, 0))),
               hdh_18 = as.vector(crossprod(w, pmax(18 - h, 0))))
  }))
  setkey(out, region, sf_id, date_time)
  out[]
}
read_nc_times <- function(nc_path) {
  nc <- nc_open(nc_path); on.exit(nc_close(nc))
  u <- ncatt_get(nc, "valid_time", "units")$value
  v <- ncvar_get(nc, "valid_time")
  if (grepl("seconds since", u)) as.POSIXct(sub("seconds since ", "", u), tz = "UTC") + v
  else as.POSIXct(sub("hours since ", "", u), tz = "UTC") + v * 3600
}
grid_weights <- function(template_file) {
  template <- rast(template_file)[[1]]
  pop <- project(aggregate(rast(POP_FILE), fact = 32, fun = "sum", na.rm = TRUE), template, method = "bilinear")
  one <- function(shp, label) {
    v <- vect(st_read(shp, quiet = TRUE))
    ex <- as.data.table(terra::extract(pop, v, cells = TRUE, weights = TRUE, exact = TRUE))
    setnames(ex, c("poly_id", "pop", "cell", "weight"))
    ex <- ex[!is.na(pop) & pop > 0]
    ex[, ID := as.integer(as.data.frame(v)$ID)[poly_id]]
    ex[, w := pop * weight / sum(pop * weight), by = ID]
    ex[, .(sf = label, ID, cell = as.integer(cell), w)]
  }
  w <- normalize_ercot_id(rbindlist(lapply(names(SF_MAP), function(reg) one(SHAPE_FILES[[reg]], SF_MAP[[reg]]))))
  setkey(w, sf, ID, cell)
  w
}
build_ba <- function(nc_files, pop) {
  cells <- pop[, sort(unique(cell))]
  template <- rast(nc_files[1])
  out <- rbindlist(lapply(nc_files, function(f) {
    r <- rast(f)
    stopifnot(compareGeom(r, template, lyrs = FALSE, stopOnError = FALSE))
    times <- read_nc_times(f)
    vals <- as.matrix(terra::extract(r, cells)) - 273.15
    stopifnot(ncol(vals) == length(times), all(diff(as.numeric(times)) == 3600))
    res <- weight_to_ba(pop, cells, vals, times, rescale = TRUE)
    cat(sprintf("  %s: %d BA-hours, %d cells\n", basename(f), nrow(res), length(cells)))
    res
  }))
  setkey(out, region, sf_id, date_time)
  out[]
}

# --- BA-level ERA5 series: built from the monthly files, or read from the archive ---
if (length(nc_files) == 36) {
  r0 <- rast(nc_files[1])
  cat(sprintf("ERA5 grid: %d x %d cells, %.3f degree, %d layers in the first file\n", nrow(r0), ncol(r0), res(r0)[1], nlyr(r0)))
  w_era5 <- grid_weights(nc_files[1])
  cat(sprintf("Population weights: %d cells, %d regions\n", uniqueN(w_era5$cell), uniqueN(w_era5[, .(sf, ID)])))
  t0 <- Sys.time()
  wx <- build_ba(nc_files, w_era5)
  cat(sprintf("BA series built in %.1f min: %d BA-hours\n", as.numeric(difftime(Sys.time(), t0, units = "mins")), nrow(wx)))
  stopifnot(!anyDuplicated(wx[, .(region, sf_id, date_time)]), uniqueN(wx[, .(region, sf_id)]) == 31)
  if (file.exists(ARCHIVED)) {
    a <- readRDS(ARCHIVED)
    stopifnot(identical(a[, .(region, sf_id, date_time)], wx[, .(region, sf_id, date_time)]),
              max(abs(a$temp - wx$temp)) < 1e-9, max(abs(a$cdh_18 - wx$cdh_18)) < 1e-9, max(abs(a$hdh_18 - wx$hdh_18)) < 1e-9)
    cat("The rebuilt series equals the archived", ARCHIVED, "\n")
  } else {
    saveRDS(wx, ARCHIVED)
    cat("BA series saved to", ARCHIVED, "\n")
  }
} else {
  wx <- readRDS(ARCHIVED)
  cat(sprintf("Archived BA series read: %d BA-hours\n", nrow(wx)))
}

# --- Demand model on the aligned sample: ERA5 in place of ERA5-Land ---
ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))
PRODUCTS <- c("era5", "narr", "merra2")
for (reg in names(ALL_DATA)) for (p in PRODUCTS) {
  if (!"sf_id" %in% names(ALL_DATA[[reg]][[p]])) ALL_DATA[[reg]][[p]][, sf_id := 1L]
  ALL_DATA[[reg]][[p]][, sf_id := as.integer(sf_id)]
  setorder(ALL_DATA[[reg]][[p]], sf_id, date_time)
}
ERA5_025 <- lapply(names(ALL_DATA), function(reg) {
  d <- copy(ALL_DATA[[reg]]$era5)
  d[, c("temp", "cdh_18", "hdh_18") := NULL]
  if ("climH" %in% names(d)) d[, c("climH", "climC") := NULL]
  m <- merge(d, wx[region == reg, .(sf_id, date_time, temp, cdh_18, hdh_18)], by = c("sf_id", "date_time"), all.x = TRUE)
  stopifnot(nrow(m) == nrow(d), !anyNA(m$temp))
  setorder(m, sf_id, date_time)
  m
})
names(ERA5_025) <- names(ALL_DATA)

# Temperature agreement with ERA5-Land at the BA level
tcmp <- rbindlist(lapply(names(ALL_DATA), function(reg) {
  a <- ALL_DATA[[reg]]$era5[, .(sf_id, date_time, t_land = temp)]
  b <- ERA5_025[[reg]][, .(sf_id, date_time, t_era5 = temp)]
  out <- merge(a, b, by = c("sf_id", "date_time"))[, .(mean_bias_era5_minus_land = mean(t_era5 - t_land),
                                                        mean_abs_diff = mean(abs(t_era5 - t_land)), cor = cor(t_era5, t_land)), by = sf_id]
  out[, region := reg]
  out
}))

# Cross-validation and DM tests
rows <- list()
for (reg in names(ALL_DATA)) {
  for (i in ERA5_025[[reg]][, sort(unique(sf_id))]) {
    ba_new <- ERA5_025[[reg]][sf_id == i]
    cvn <- cv_r2_one_ba(ba_new, WEATHER_FORMULA, YEARS)
    dms <- lapply(PRODUCTS, function(p) dm_test_ba(ba_new, ALL_DATA[[reg]][[p]][sf_id == i], WEATHER_FORMULA, YEARS))
    names(dms) <- PRODUCTS
    rows[[length(rows) + 1]] <- data.table(region = reg, sf_id = i,
      rmse_era5_0p25 = cvn[["test_RMSE"]], r2_era5_0p25 = cvn[["test_R2"]],
      dm_vs_era5land = dms$era5$test_stat, p_vs_era5land = dms$era5$p_value,
      dm_vs_narr = dms$narr$test_stat, p_vs_narr = dms$narr$p_value,
      dm_vs_merra2 = dms$merra2$test_stat, p_vs_merra2 = dms$merra2$p_value)
    cat(sprintf("  %s BA %2d: RMSE ERA5 %.4f; DM vs ERA5-Land %+5.2f, vs NARR %+5.2f, vs MERRA2 %+5.2f\n", reg, i,
                cvn[["test_RMSE"]], dms$era5$test_stat, dms$narr$test_stat, dms$merra2$test_stat))
  }
}
res <- rbindlist(rows)

# Join the main results and the coarsened arms
cv <- fread(file.path(TABLE_DIR, "cv_results_all.csv"))
cv <- dcast(cv[, .(region, sf_id = BA, dataset, rmse = weather_test_RMSE, r2 = weather_test_R2)],
            region + sf_id ~ dataset, value.var = c("rmse", "r2"))
co <- fread(file.path(TABLE_DIR, "coarsening_experiment_full.csv"))[, .(region, sf_id = BA, rmse_coarse3x = RMSE_coarse3x,
                                                                      rmse_coarse5x = RMSE_coarse5x, r2_coarse3x = R2_coarse3x, r2_coarse5x = R2_coarse5x)]
res <- Reduce(function(a, b) merge(a, b, by = c("region", "sf_id")), list(res, cv, co, tcmp))
res[, `:=`(pct_vs_era5land = 100 * (rmse_era5_0p25 / rmse_era5 - 1),
           pct_vs_coarse3x = 100 * (rmse_era5_0p25 / rmse_coarse3x - 1),
           pct_vs_narr = 100 * (rmse_era5_0p25 / rmse_narr - 1),
           pct_vs_merra2 = 100 * (rmse_era5_0p25 / rmse_merra2 - 1),
           pct_era5land_vs_narr = 100 * (rmse_era5 / rmse_narr - 1))]
setorder(res, region, sf_id)
fwrite(res, file.path(TABLE_DIR, "era5_0p25_by_ba.csv"))

summ <- res[, .(n_ba = .N,
                rmse_era5land = mean(rmse_era5), rmse_era5_0p25 = mean(rmse_era5_0p25), rmse_coarse3x = mean(rmse_coarse3x),
                rmse_narr = mean(rmse_narr), rmse_merra2 = mean(rmse_merra2),
                pct_era5_vs_era5land_regmean = 100 * (mean(rmse_era5_0p25) / mean(rmse_era5) - 1),
                pct_era5_vs_narr_regmean = 100 * (mean(rmse_era5_0p25) / mean(rmse_narr) - 1),
                pct_era5land_vs_narr_regmean = 100 * (mean(rmse_era5) / mean(rmse_narr) - 1),
                pct_era5_vs_merra2_regmean = 100 * (mean(rmse_era5_0p25) / mean(rmse_merra2) - 1),
                n_era5_below_era5land = sum(rmse_era5_0p25 < rmse_era5),
                n_sig_era5land_better = sum(p_vs_era5land < 0.05 & dm_vs_era5land > 0, na.rm = TRUE),
                n_sig_era5_better_than_land = sum(p_vs_era5land < 0.05 & dm_vs_era5land < 0, na.rm = TRUE),
                n_era5_below_narr = sum(rmse_era5_0p25 < rmse_narr),
                n_sig_era5_vs_narr = sum(p_vs_narr < 0.05 & dm_vs_narr < 0, na.rm = TRUE),
                n_sig_narr_vs_era5 = sum(p_vs_narr < 0.05 & dm_vs_narr > 0, na.rm = TRUE),
                n_era5_below_merra2 = sum(rmse_era5_0p25 < rmse_merra2),
                n_sig_era5_vs_merra2 = sum(p_vs_merra2 < 0.05 & dm_vs_merra2 < 0, na.rm = TRUE),
                n_sig_merra2_vs_era5 = sum(p_vs_merra2 < 0.05 & dm_vs_merra2 > 0, na.rm = TRUE),
                mean_abs_temp_diff_vs_land = mean(mean_abs_diff), mean_bias_vs_land = mean(mean_bias_era5_minus_land)),
            by = region]
summ[, region := factor(region, levels = c("east", "west", "ercot"))]
setorder(summ, region)
fwrite(summ, file.path(TABLE_DIR, "era5_0p25_summary.csv"))

# --- LaTeX table ---
fmt_pct <- function(x) ifelse(abs(x) < 0.05, "0.0", ifelse(x < 0, sprintf("$-%.1f$", abs(x)), sprintf("$+%.1f$", x)))
lab <- c(east = "East", west = "West", ercot = "ERCOT")
tex <- c(
  "\\begin{table}[htbp]",
  "\\centering",
  paste0("\\caption{ERA5 at 0.25$^\\circ$ against ERA5-Land (Weather Model, leave-one-year-out, fold-averaged RMSE of log demand). ",
         "ERA5 is the 31~km atmospheric reanalysis from which ERA5-Land is derived; it serves as a diagnostic, not as a fourth candidate product, and is processed with the population weighting and code of the ERA5-Land arms of Table~\\ref{tab:coarsening}. ",
         "ERA5-C3x is ERA5-Land block-averaged to 0.3$^\\circ$. \\% diff is the difference of regional mean RMSE relative to the second product; ",
         "lower counts the BAs in which ERA5 has the lower RMSE; DM counts the BAs with a significant Diebold-Mariano difference at the 5\\% level, favoring ERA5 / favoring the second product.}"),
  "\\label{tab:era5_vs_era5land}",
  "\\footnotesize",
  "\\setlength{\\tabcolsep}{4pt}",
  "\\begin{tabular}{l cccc ccc ccc}",
  "\\toprule",
  " & \\multicolumn{4}{c}{Regional mean RMSE} & \\multicolumn{3}{c}{ERA5 vs.\\ ERA5-Land} & \\multicolumn{3}{c}{ERA5 vs.\\ NARR} \\\\",
  "\\cmidrule(lr){2-5} \\cmidrule(lr){6-8} \\cmidrule(lr){9-11}",
  "Region (BAs) & ERA5-Land & ERA5-C3x & ERA5 & NARR & \\% diff & lower & DM & \\% diff & lower & DM \\\\",
  "\\midrule",
  summ[, sprintf("%s (%d) & %.4f & %.4f & %.4f & %.4f & %s & %d & %d / %d & %s & %d & %d / %d \\\\",
                 lab[as.character(region)], n_ba, rmse_era5land, rmse_coarse3x, rmse_era5_0p25, rmse_narr,
                 fmt_pct(pct_era5_vs_era5land_regmean), n_era5_below_era5land, n_sig_era5_better_than_land, n_sig_era5land_better,
                 fmt_pct(pct_era5_vs_narr_regmean), n_era5_below_narr, n_sig_era5_vs_narr, n_sig_narr_vs_era5)],
  "\\bottomrule",
  "\\end{tabular}",
  "\\end{table}")
writeLines(tex, file.path(TABLE_DIR, "table_era5_vs_era5land.tex"))

cat("\n=== ERA5 (0.25 degree) against ERA5-Land, NARR and MERRA2: Weather Model, leave-one-year-out ===\n")
print(summ[, .(region, n_ba, rmse_land = round(rmse_era5land, 4), rmse_era5 = round(rmse_era5_0p25, 4), rmse_c3x = round(rmse_coarse3x, 4),
               rmse_narr = round(rmse_narr, 4), pct_E_vs_L = round(pct_era5_vs_era5land_regmean, 1),
               E_below_L = n_era5_below_era5land, sig_L = n_sig_era5land_better, sig_E = n_sig_era5_better_than_land,
               pct_E_vs_N = round(pct_era5_vs_narr_regmean, 1), pct_L_vs_N = round(pct_era5land_vs_narr_regmean, 1),
               E_below_N = n_era5_below_narr, sig_EN = n_sig_era5_vs_narr, sig_NE = n_sig_narr_vs_era5,
               pct_E_vs_M = round(pct_era5_vs_merra2_regmean, 1), E_below_M = n_era5_below_merra2, sig_EM = n_sig_era5_vs_merra2, sig_ME = n_sig_merra2_vs_era5,
               tdiff = round(mean_abs_temp_diff_vs_land, 2), bias = round(mean_bias_vs_land, 2))])
cat("\nERA5 comparison complete. Results saved to output/tables/\n")
