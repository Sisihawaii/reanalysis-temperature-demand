# 11_perturbation_analysis.R
# Grid-cell temperature perturbation analysis (+1 / +2 degC).
#
# For each product, CDH/HDH are recomputed at every grid cell from
# perturbed cell temperatures (equivalently: thresholds 17 and 16 degC on
# unperturbed temperatures), then population-weighted to BA level with the
# same cells and weights used for the unperturbed baseline. Weights are
# rescaled to sum to one over the cells with data (ERA5-Land has no value over
# open water), as 01_load_data.R does for the archived inputs, so that for a
# +1 degC shift dCDH - dHDH = 1 for every product and the fitted coefficients
# are on comparable units. Each response is also split into the parts due to
# the CDH and HDH terms (perturbing one term at a time). Before any
# publication output is written, the unperturbed reconstruction must
# reproduce the paper's aligned BA degree hours for all 31 BAs and all
# hours within TOL_MEAN / TOL_MAX. Perturbation deltas (perturbed minus
# baseline, same grid) are then applied to the aligned BA data on which
# each Weather Model is fitted.
#
# Two stages:
#   Stage 1 (Parts A-C, ~1-2 h, ~30 GB RAM): cell-level temperatures -> BA-level
#     baseline and perturbed degree hours, saved as an INTERMEDIATE file in
#     output/intermediate/ (an input to the validation gate, not a result).
#   Stage 2 (Parts D-F, ~3-15 min): validation gate, model fitting, outputs.
#     Set CH3_PERTURB_STAGE2_ONLY=1 to rerun stage 2 from the saved
#     intermediate (which is re-validated against the aligned data).
#
# Stale-output protection: all publication outputs from a previous run are
# deleted at start-up, stage 2 writes to a staging directory, and files are
# promoted to their final locations only after the gate has passed and all
# outputs have been produced. A failed run therefore leaves no perturbation
# table for the paper to compile (the \input fails), while the validation
# CSV is always kept for diagnosis.
#
# Inputs (paths defined in 00_setup.R; see data/README.md and README,
# "Perturbation analysis"):
#   MERRA2 : CELL_FILES$merra2_temp + CELL_FILES$merra2_pop   (data/cells/)
#   NARR   : CELL_FILES$narr_temp   + CELL_FILES$narr_pop     (data/cells/)
#   ERA5   : monthly ERA5-Land NetCDFs (ERA5LAND_DIR), POP_FILE, SHAPE_FILES.
#            Population weights are rebuilt on the monthly NetCDF template
#            exactly as in 10c_native_control.R; the ERA5-Land population
#            weight file of the original preprocessing indexes a different
#            raster layout and must not be used with these files.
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

library(splines)
library(terra)
library(sf)
library(ncdf4)

ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))

ERA5_NC_DIR <- ERA5LAND_DIR   # from 00_setup.R; POP_FILE, SHAPE_FILES and CELL_FILES likewise
STAGE2_ONLY <- Sys.getenv("CH3_PERTURB_STAGE2_ONLY", unset = "0") == "1"

THRESHOLDS    <- c(18, 17, 16)   # baseline, +1 degC, +2 degC
PERTURBATIONS <- c(1, 2)
TOL_MEAN <- 0.01    # degree-hours: mean |reconstructed - original| per BA (ERA5-Land)
TOL_MAX  <- 0.10    # degree-hours: max  |reconstructed - original| per BA (ERA5-Land)
SF_MAP   <- c(east = "e.15", west = "w.15", ercot = "m.t")
DATASETS <- c("era5", "narr", "merra2")
DH_COLS  <- as.vector(outer(c("cdh_", "hdh_"), THRESHOLDS, paste0))

INT_DIR   <- file.path(OUT_DIR, "intermediate")
STAGE_DIR <- file.path(TABLE_DIR, "perturbation_staging")
dir.create(INT_DIR, showWarnings = FALSE); dir.create(STAGE_DIR, showWarnings = FALSE)
INT_FILE  <- file.path(INT_DIR, "perturbation_ba_degree_hours.RDS")
INT_POP   <- file.path(INT_DIR, "popweight_era5land_nc_template.RDS")

FINAL_FILES <- c(
  file.path(TABLE_DIR, c("perturbation_sensitivity.csv", "perturbation_summary.csv",
                         "perturbation_paired.csv", "perturbation_stability.csv",
                         "perturbation_decomposition.csv", "perturbation_decomposition_summary.csv",
                         "perturbation_smearing_check.csv",
                         "table_perturbation.tex", "table_perturbation_stability.tex",
                         "table_perturbation_decomposition.tex")),
  file.path(FIG_DIR, "fig_perturbation_sensitivity.pdf"))
staged <- function(final_path) file.path(STAGE_DIR, basename(final_path))

cat("=== Grid-Cell Perturbation Analysis ===\n")
stale <- FINAL_FILES[file.exists(FINAL_FILES)]
if (length(stale)) {
  invisible(file.remove(stale))
  cat(sprintf("Removed %d stale publication output(s) from a previous run.\n", length(stale)))
}
invisible(file.remove(list.files(STAGE_DIR, full.names = TRUE)))
VALID_FILE <- file.path(TABLE_DIR, "perturbation_validation.csv")
if (file.exists(VALID_FILE)) invisible(file.remove(VALID_FILE))   # rewritten by this run's gate

# ============================================================
# Helpers
# ============================================================
add_degree_hours <- function(dt) {
  dt <- setalloccol(dt)   # objects from readRDS lack over-allocation, so := inside a function would act on a copy
  for (th in THRESHOLDS) {
    dt[, paste0("cdh_", th) := pmax(value - th, 0)]
    dt[, paste0("hdh_", th) := pmax(th - value, 0)]
  }
  dt
}

aggregate_to_ba <- function(cell_dt, pop_dt) {
  pop_split <- split(pop_dt, by = c("sf", "ID"), drop = TRUE)
  invisible(lapply(pop_split, function(dt) setkey(dt, cell)))
  setkey(cell_dt, cell)
  results <- rbindlist(lapply(pop_split, function(ba_pop) {
    ba_temp <- cell_dt[ba_pop, on = "cell", nomatch = 0]
    if (nrow(ba_temp) == 0) return(NULL)
    agg <- lapply(DH_COLS, function(col) substitute(sum(X * w) / sum(w), list(X = as.name(col))))
    names(agg) <- DH_COLS
    agg$wsum <- quote(sum(w))   # retained weight mass: below one where ERA5-Land cells lack data
    out <- ba_temp[, eval(as.call(c(quote(list), agg))), by = date_time]
    out[, sf := ba_pop$sf[1]]
    out[, ID := as.integer(ba_pop$ID[1])]
    out
  }))
  setkey(results, sf, ID, date_time)
  results
}

# ERCOT polygon carries shapefile OBJECTID 5723; the aligned demand data uses sf_id 1
normalize_ercot_id <- function(pop_dt) {
  pop_dt[, ID := as.integer(ID)]
  pop_dt[sf == "m.t", ID := 1L]
  pop_dt
}

if (!STAGE2_ONLY) {
# ============================================================
# Part A: MERRA2 — saved cell-level temperatures
# ============================================================
cat("\n--- Part A: MERRA2 (cell-level data) ---\n")
temp_merra2 <- readRDS(CELL_FILES$merra2_temp)
pop_merra2  <- as.data.table(readRDS(CELL_FILES$merra2_pop))[sf %in% SF_MAP]
pop_merra2  <- normalize_ercot_id(pop_merra2)
temp_merra2 <- add_degree_hours(temp_merra2)
ba_merra2 <- aggregate_to_ba(temp_merra2, pop_merra2)
cat(sprintf("  MERRA2: %d BA-hours, %d BAs\n", nrow(ba_merra2), uniqueN(ba_merra2[, .(sf, ID)])))
rm(temp_merra2); gc()

# ============================================================
# Part B: NARR — saved cell-level temperatures (spline-interpolated hourly, degC)
# ============================================================
cat("\n--- Part B: NARR (cell-level data) ---\n")
temp_narr <- setalloccol(readRDS(CELL_FILES$narr_temp))
temp_narr[, date_time := date_time - 3600]   # archived NARR stamps are one hour late (see 01_load_data.R)
temp_narr <- temp_narr[data.table::year(date_time) %in% 2016:2018]
pop_narr  <- as.data.table(readRDS(CELL_FILES$narr_pop))[sf %in% SF_MAP]
pop_narr  <- normalize_ercot_id(pop_narr)
temp_narr <- add_degree_hours(temp_narr)
ba_narr <- aggregate_to_ba(temp_narr, pop_narr)
cat(sprintf("  NARR: %d BA-hours, %d BAs\n", nrow(ba_narr), uniqueN(ba_narr[, .(sf, ID)])))
rm(temp_narr); gc()

# ============================================================
# Part C: ERA5-Land — monthly NetCDFs with weights built on the same template
# ============================================================
cat("\n--- Part C: ERA5-Land (monthly NetCDF, weights on NetCDF template) ---\n")
nc_files <- sort(list.files(ERA5_NC_DIR, pattern = "^era5land_t2m_.*\\.nc$", full.names = TRUE))
stopifnot(length(nc_files) == 36)

sf_e15 <- st_read(SHAPE_FILES[["east"]], quiet = TRUE)
sf_w15 <- st_read(SHAPE_FILES[["west"]], quiet = TRUE)
sf_er  <- st_read(SHAPE_FILES[["ercot"]], quiet = TRUE)

r_template <- terra::rast(nc_files[1])
pop_raw <- terra::rast(POP_FILE)
pop_agg <- terra::aggregate(pop_raw, fact = 32, fun = "sum", na.rm = TRUE)  # as in 10c and the original pipeline
pop     <- terra::project(pop_agg, r_template[[1]], method = "bilinear")

calc_pop_weights <- function(ba_sf, pop_rast, sf_label) {
  ba_vect <- terra::vect(ba_sf)
  ex <- terra::extract(pop_rast, ba_vect, cells = TRUE, weights = TRUE, exact = TRUE)
  setDT(ex)
  setnames(ex, names(ex), c("poly_id", "pop", "cell", "weight"))
  ex <- ex[!is.na(pop) & pop > 0]
  ba_ids <- as.integer(as.data.frame(ba_vect)$ID)
  ex[, ID := ba_ids[poly_id]]
  ex[, w.pop := pop * weight]
  ex[, w := w.pop / sum(w.pop), by = ID]
  ex[, sf := sf_label]
  ex[, .(sf, ID, cell = as.integer(cell), w)]
}
pop_era5 <- rbindlist(list(calc_pop_weights(sf_e15, pop, "e.15"),
                           calc_pop_weights(sf_w15, pop, "w.15"),
                           calc_pop_weights(sf_er,  pop, "m.t")))
pop_era5 <- normalize_ercot_id(pop_era5)
setkey(pop_era5, sf, ID, cell)
era5_cells <- pop_era5[, unique(cell)]
cat(sprintf("  ERA5-Land weights: %d BAs, %d unique cells on %dx%d template\n",
            uniqueN(pop_era5[, .(sf, ID)]), length(era5_cells), nrow(r_template), ncol(r_template)))
saveRDS(pop_era5, INT_POP)
rm(pop_raw, pop_agg, pop, r_template); gc()

read_nc_times <- function(nc_path) {
  nc <- nc_open(nc_path)
  time_var <- ncvar_get(nc, "valid_time")
  time_units <- ncatt_get(nc, "valid_time", "units")$value
  nc_close(nc)
  if (grepl("seconds since", time_units)) {
    as.POSIXct(sub("seconds since ", "", time_units), tz = "UTC") + time_var
  } else {
    as.POSIXct(sub("hours since ", "", time_units), tz = "UTC") + time_var * 3600
  }
}

era5_monthly <- vector("list", length(nc_files))
for (i in seq_along(nc_files)) {
  cat(sprintf("  %s (%d/%d) ", basename(nc_files[i]), i, length(nc_files)))
  times <- read_nc_times(nc_files[i])
  vals <- terra::extract(rast(nc_files[i]), era5_cells)
  if ("ID" %in% names(vals)) vals$ID <- NULL
  vals_mat <- as.matrix(vals)
  n_times <- ncol(vals_mat)
  dt <- data.table(cell = rep(era5_cells, n_times),
                   date_time = rep(times[1:n_times], each = length(era5_cells)),
                   value = as.vector(vals_mat) - 273.15)
  dt <- dt[!is.na(value)]
  dt <- add_degree_hours(dt)
  era5_monthly[[i]] <- aggregate_to_ba(dt, pop_era5)
  cat(sprintf("-> %d BA-hours\n", nrow(era5_monthly[[i]])))
  rm(dt, vals, vals_mat); gc()
}
ba_era5 <- rbindlist(era5_monthly)
setkey(ba_era5, sf, ID, date_time)
cat(sprintf("  ERA5-Land: %d BA-hours, %d BAs\n", nrow(ba_era5), uniqueN(ba_era5[, .(sf, ID)])))
rm(era5_monthly); gc()

ba_recon <- list(era5 = ba_era5, narr = ba_narr, merra2 = ba_merra2)
saveRDS(rbindlist(ba_recon, idcol = "dataset"), INT_FILE)
cat(sprintf("  Saved intermediate BA degree hours (unvalidated input to the gate): %s\n", INT_FILE))
} else {
  stopifnot(file.exists(INT_FILE))
  cat(sprintf("\nStage 2 only: loading intermediate BA degree hours saved %s\n",
              format(file.info(INT_FILE)$mtime, "%Y-%m-%d %H:%M")))
  ba_recon <- split(readRDS(INT_FILE), by = "dataset", keep.by = FALSE)
  for (d in names(ba_recon)) setkey(ba_recon[[d]], sf, ID, date_time)
  if (!all(sapply(ba_recon, function(x) "wsum" %in% names(x))))
    stop("The intermediate predates the weight rescaling (no wsum column); rerun stage 1.")
}

# ============================================================
# Part D: Validation gate — abort before writing any publication output on failure
# ============================================================
cat("\n--- Part D: Validating baseline reconstruction ---\n")

# NARR and MERRA2 are rebuilt from the cells and weights of the original pipeline, so they must
# match to machine precision; ERA5-Land weights are rebuilt on another grid (TOL_MEAN, TOL_MAX).
# Tolerances apply to every BA (CDH and HDH errors pooled within the BA).
tol_for <- function(ds) if (ds == "era5") c(mean = TOL_MEAN, max = TOL_MAX) else c(mean = 1e-9, max = 1e-9)

validate_one <- function(ds, reg) {
  orig <- ALL_DATA[[reg]][[ds]][, .(ID = as.integer(sf_id), date_time, cdh_18, hdh_18)]
  rec  <- ba_recon[[ds]][sf == SF_MAP[[reg]], .(ID, date_time, cdh_18, hdh_18)]
  m <- merge(orig, rec, by = c("ID", "date_time"), suffixes = c("_orig", "_rec"))
  err <- c(abs(m$cdh_18_rec - m$cdh_18_orig), abs(m$hdh_18_rec - m$hdh_18_orig))
  by_ba <- m[, .(e = c(abs(cdh_18_rec - cdh_18_orig), abs(hdh_18_rec - hdh_18_orig))), by = ID][
    , .(mean_e = mean(e), max_e = max(e)), by = ID]
  tol <- tol_for(ds)
  out <- data.table(
    dataset = ds, region = reg,
    n_ba_orig = uniqueN(orig$ID), n_ba_recon = uniqueN(rec$ID),
    ids_match = identical(sort(unique(orig$ID)), sort(unique(rec$ID))),
    keys_unique = !anyDuplicated(orig[, .(ID, date_time)]) & !anyDuplicated(rec[, .(ID, date_time)]),
    n_hours_orig = nrow(orig), n_hours_matched = nrow(m),
    mean_abs_err = mean(err), max_abs_err = max(err),
    max_ba_mean_err = max(by_ba$mean_e), tol_mean = tol[["mean"]], tol_max = tol[["max"]]
  )
  out[, coverage_ok := n_hours_matched == n_hours_orig]   # with unique keys: every aligned BA-hour matched once
  out[, tol_ok := all(by_ba$mean_e <= tol[["mean"]]) & all(by_ba$max_e <= tol[["max"]])]
  out[, pass := ids_match & keys_unique & coverage_ok & tol_ok]
  out
}

validation <- rbindlist(lapply(names(SF_MAP), function(reg)
  rbindlist(lapply(DATASETS, validate_one, reg = reg))))
for (j in seq_len(nrow(validation))) with(validation[j], cat(sprintf(
  "  %-6s %-5s: BAs %d/%d (ids %s), hours %d/%d, mean|err|=%.2e, max|err|=%.2e -> %s\n",
  toupper(dataset), toupper(region), n_ba_recon, n_ba_orig, ids_match,
  n_hours_matched, n_hours_orig, mean_abs_err, max_abs_err, if (pass) "PASS" else "FAIL")))
validation[, run_time := format(Sys.time(), "%Y-%m-%d %H:%M")]
fwrite(validation, VALID_FILE)   # always kept, also on failure

n_ba_total <- validation[, sum(n_ba_recon[ids_match]), by = dataset][, V1]
if (!all(validation$pass) || !all(n_ba_total == 31)) {
  stop("Baseline reconstruction validation FAILED (see perturbation_validation.csv). No publication output written.")
}
cat("  All validation gates passed: 31 BAs x 3 products, full hour coverage, within tolerance.\n")

# ============================================================
# Part E: Fit Weather Models and predict demand under perturbation
# ============================================================
cat("\n--- Part E: Fitting models and predicting ---\n")

# Common peak hours: top 1% of observed demand per BA (demand is identical across products)
peak_hours <- list()
for (reg in names(SF_MAP)) {
  d <- ALL_DATA[[reg]][["era5"]]
  for (sid in sort(unique(d$sf_id))) {
    di <- d[sf_id == sid]
    peak_hours[[paste(reg, sid)]] <- di[demand >= quantile(demand, 0.99), date_time]
  }
}

WINDOWS <- c("annual", "summer", "winter", "peak")
window_idx <- function(rows, peak_dt) list(
  annual = rep(TRUE, nrow(rows)),
  summer = rows$month %in% 6:8,              # local month from the aligned demand data
  winter = rows$month %in% c(12, 1, 2),
  peak   = rows$date_time %in% peak_dt)

# Each BA's ratio of summed exp(prediction) over identical hours is invariant to a constant
# retransformation (smearing) factor. Sums are kept so that regional totals can be formed;
# those add BAs, so BA-specific factors would reweight them (checked in Part F).
response_sums <- function(base_pred, pert_pred, idx) {
  out <- list()
  for (w in WINDOWS) {
    out[[paste0("base_", w)]] <- sum(exp(base_pred[idx[[w]]]))
    out[[paste0("pert_", w)]] <- sum(exp(pert_pred[idx[[w]]]))
    out[[paste0("pct_", w)]]  <- (out[[paste0("pert_", w)]] / out[[paste0("base_", w)]] - 1) * 100
  }
  out
}

results <- list(); stability <- list(); decomp <- list()
for (reg in names(SF_MAP)) {
  for (ds in DATASETS) {
    recon <- ba_recon[[ds]][sf == SF_MAP[[reg]]]
    d_all <- ALL_DATA[[reg]][[ds]]
    for (sid in sort(unique(d_all$sf_id))) {
      DW_i  <- d_all[sf_id == sid]
      rec_i <- recon[ID == sid, c("date_time", DH_COLS), with = FALSE]
      setnames(rec_i, DH_COLS, paste0("r", DH_COLS))
      matched <- merge(DW_i, rec_i, by = "date_time")
      stopifnot(nrow(matched) == nrow(DW_i))
      setorder(matched, date_time)
      m_recon <- recon[ID == sid, mean(wsum)]

      fit <- lm(WEATHER_FORMULA, data = matched)
      base_pred <- predict(fit, matched)
      idx <- window_idx(matched, peak_hours[[paste(reg, sid)]])
      b_cdh <- unname(coef(fit)["cdh_18"]); b_hdh <- unname(coef(fit)["hdh_18"])
      smear <- mean(exp(residuals(fit)))   # Duan smearing factor, used only for the Part F check

      for (k in PERTURBATIONS) {
        th <- 18 - k
        d_cdh <- matched[[paste0("rcdh_", th)]] - matched$rcdh_18
        d_hdh <- matched[[paste0("rhdh_", th)]] - matched$rhdh_18
        pert <- copy(matched)[, `:=`(cdh_18 = cdh_18 + d_cdh, hdh_18 = hdh_18 + d_hdh)]
        pert_pred <- predict(fit, pert)
        rs <- response_sums(base_pred, pert_pred, idx)
        results[[length(results) + 1]] <- c(list(
          region = reg, BA = sid, dataset = ds, delta_T = k,
          coef_cdh = b_cdh, coef_hdh = b_hdh, smear = smear,
          dcdh_summer = mean(d_cdh[idx$summer]),
          dhdh_winter = mean(d_hdh[idx$winter]),
          mean_demand = mean(matched$demand), n_hours = nrow(matched)), rs)

        # One weather term perturbed at a time, for the CDH/HDH decomposition
        rs_c <- response_sums(base_pred, predict(fit, copy(matched)[, cdh_18 := cdh_18 + d_cdh]), idx)
        rs_h <- response_sums(base_pred, predict(fit, copy(matched)[, hdh_18 := hdh_18 + d_hdh]), idx)
        decomp[[length(decomp) + 1]] <- rbindlist(lapply(WINDOWS, function(w) data.table(
          region = reg, BA = sid, dataset = ds, delta_T = k, window = w,
          m_recon = m_recon, coef_cdh = b_cdh, coef_hdh = b_hdh,
          dcdh = mean(d_cdh[idx[[w]]]), dhdh = mean(d_hdh[idx[[w]]]),
          base = rs[[paste0("base_", w)]], pert = rs[[paste0("pert_", w)]],
          pert_cdh_only = rs_c[[paste0("pert_", w)]], pert_hdh_only = rs_h[[paste0("pert_", w)]])))

        if (k == 1) for (yr in 2016:2018) {   # leave-one-year-out refits, evaluated on the full sample
          fit_y <- lm(WEATHER_FORMULA, data = matched[year != yr])
          rs_y <- response_sums(predict(fit_y, matched), predict(fit_y, pert), idx)
          stability[[length(stability) + 1]] <- data.table(
            region = reg, BA = sid, dataset = ds, excluded_year = yr,
            pct_summer = rs_y$pct_summer, pct_winter = rs_y$pct_winter, pct_peak = rs_y$pct_peak)
        }
      }
    }
    cat(sprintf("  %s %s: done\n", toupper(reg), ds))
  }
}

results_df <- rbindlist(lapply(results, as.data.table))
stability_df <- rbindlist(stability)
stopifnot(nrow(results_df) == 31 * length(DATASETS) * length(PERTURBATIONS))
fwrite(results_df, staged(file.path(TABLE_DIR, "perturbation_sensitivity.csv")))

# ============================================================
# Part F: Summaries, tables, and figure (written to staging, promoted at the end)
# ============================================================
# Equal-BA means, and interconnect totals = change in the summed predicted demand of the
# region's BAs within each window (equivalently, BA responses weighted by the window's own
# baseline predicted demand).
summary_dt <- results_df[, .(
  n_ba = .N,
  mean_annual = mean(pct_annual), mean_summer = mean(pct_summer),
  mean_winter = mean(pct_winter), mean_peak = mean(pct_peak),
  tot_annual = (sum(pert_annual) / sum(base_annual) - 1) * 100,
  tot_summer = (sum(pert_summer) / sum(base_summer) - 1) * 100,
  tot_winter = (sum(pert_winter) / sum(base_winter) - 1) * 100,
  tot_peak   = (sum(pert_peak)   / sum(base_peak)   - 1) * 100,
  sd_summer = sd(pct_summer), sd_peak = sd(pct_peak),
  mean_coef_cdh = mean(coef_cdh), mean_coef_hdh = mean(coef_hdh),
  mean_dcdh_summer = mean(dcdh_summer), mean_dhdh_winter = mean(dhdh_winter)
), by = .(region, dataset, delta_T)]
fwrite(summary_dt, staged(file.path(TABLE_DIR, "perturbation_summary.csv")))

# A regional total adds exponentiated predictions across BAs, so BA-specific retransformation
# factors would reweight the BAs. Check: totals recomputed with each model's Duan smearing
# factor minus the reported totals, in percentage points.
smear_chk <- rbindlist(lapply(WINDOWS, function(w) results_df[, .(
  window = w,
  tot = (sum(get(paste0("pert_", w))) / sum(get(paste0("base_", w))) - 1) * 100,
  tot_smeared = (sum(smear * get(paste0("pert_", w))) / sum(smear * get(paste0("base_", w))) - 1) * 100
), by = .(region, dataset, delta_T)]))
smear_chk[, diff := tot_smeared - tot]
stopifnot(max(abs(smear_chk[window == "summer"][summary_dt, on = .(region, dataset, delta_T), tot - i.tot_summer])) < 1e-9)
fwrite(smear_chk, staged(file.path(TABLE_DIR, "perturbation_smearing_check.csv")))

# Paired cross-product differences across BAs (+1 degC). The se_* columns are descriptive,
# sd / sqrt(n) of the BA-level differences (undefined for ERCOT's single BA); they do not
# reflect model-estimation uncertainty or dependence across BAs.
paired <- rbindlist(lapply(c("pct_summer", "pct_peak"), function(v) {
  w <- dcast(results_df[delta_T == 1], region + BA ~ dataset, value.var = v)
  w[, .(metric = v, n_ba = .N,
        era5_minus_narr = mean(era5 - narr), se_era5_narr = sd(era5 - narr) / sqrt(.N),
        era5_minus_merra2 = mean(era5 - merra2), se_era5_merra2 = sd(era5 - merra2) / sqrt(.N),
        narr_minus_merra2 = mean(narr - merra2), se_narr_merra2 = sd(narr - merra2) / sqrt(.N)),
    by = region]
}))
fwrite(paired, staged(file.path(TABLE_DIR, "perturbation_paired.csv")))

# Year-level stability: regional equal-BA mean responses by leave-one-year-out fit
stab_sum <- stability_df[, .(mean_summer = mean(pct_summer), mean_peak = mean(pct_peak)),
                         by = .(region, dataset, excluded_year)]
stab_wide <- dcast(stab_sum, region + excluded_year ~ dataset, value.var = "mean_summer")
stab_wide[, `:=`(era5_minus_narr = era5 - narr, era5_minus_merra2 = era5 - merra2,
                 spread = pmax(era5, narr, merra2) - pmin(era5, narr, merra2))]
fwrite(stab_wide, staged(file.path(TABLE_DIR, "perturbation_stability.csv")))

# CDH/HDH decomposition. Each term's part is the response to perturbing that term alone plus
# half of the (small) interaction, so that the two parts sum exactly to the response; equal-BA
# means and, as in the main table, regional totals. m_recon is the retained weight mass of this
# script's ERA5-Land reconstruction and m_archived that of the archived inputs (both divided out).
decomp_df <- rbindlist(decomp)
decomp_df[, m_archived := 1]
mass_arch <- fread(file.path(TABLE_DIR, "era5land_weight_mass.csv"))   # written by 01_load_data.R
decomp_df[mass_arch[, .(region, BA, dataset = "era5", m)], on = .(region, BA, dataset), m_archived := i.m]
decomp_df[, `:=`(pct          = (pert / base - 1) * 100,
                 pct_cdh_only = (pert_cdh_only / base - 1) * 100,
                 pct_hdh_only = (pert_hdh_only / base - 1) * 100)]
decomp_df[, `:=`(cdh_part = (pct_cdh_only + pct - pct_hdh_only) / 2,
                 hdh_part = (pct_hdh_only + pct - pct_cdh_only) / 2)]
chk <- merge(decomp_df[window == "summer", .(region, BA, dataset, delta_T, pct)],
             results_df[, .(region, BA, dataset, delta_T, pct_summer)],
             by = c("region", "BA", "dataset", "delta_T"))
stopifnot(nrow(chk) == nrow(results_df), max(abs(chk$pct - chk$pct_summer)) < 1e-9)
setcolorder(decomp_df, c("region", "BA", "dataset", "delta_T", "window", "m_archived", "m_recon"))
fwrite(decomp_df, staged(file.path(TABLE_DIR, "perturbation_decomposition.csv")))

decomp_sum <- decomp_df[, .(
  n_ba = .N, mean_dcdh = mean(dcdh), mean_dhdh = mean(dhdh),
  mean_coef_cdh = mean(coef_cdh), mean_coef_hdh = mean(coef_hdh),
  mean_pct = mean(pct), mean_cdh_part = mean(cdh_part), mean_hdh_part = mean(hdh_part),
  tot_pct          = (sum(pert) / sum(base) - 1) * 100,
  tot_pct_cdh_only = (sum(pert_cdh_only) / sum(base) - 1) * 100,
  tot_pct_hdh_only = (sum(pert_hdh_only) / sum(base) - 1) * 100
), by = .(region, dataset, delta_T, window)]
decomp_sum[, `:=`(tot_cdh_part = (tot_pct_cdh_only + tot_pct - tot_pct_hdh_only) / 2,
                  tot_hdh_part = (tot_pct_hdh_only + tot_pct - tot_pct_cdh_only) / 2)]
fwrite(decomp_sum, staged(file.path(TABLE_DIR, "perturbation_decomposition_summary.csv")))

cat("\n=== RESULTS: % change in predicted demand (equal-BA means; interconnect totals in brackets) ===\n")
for (k in PERTURBATIONS) {
  cat(sprintf("--- +%d degC ---\n", k))
  for (r in names(SF_MAP)) {
    cat(sprintf("  %s:\n", toupper(r)))
    for (d in DATASETS) with(summary_dt[region == r & dataset == d & delta_T == k], cat(sprintf(
      "    %-7s summer %+.2f%% [%+.2f%%], winter %+.2f%% [%+.2f%%], peak %+.2f%% [%+.2f%%], annual %+.2f%% [%+.2f%%] | coefCDH %.4f, dCDH summer %.3f\n",
      toupper(d), mean_summer, tot_summer, mean_winter, tot_winter, mean_peak, tot_peak,
      mean_annual, tot_annual, mean_coef_cdh, mean_dcdh_summer)))
    sv <- summary_dt[region == r & delta_T == k, mean_summer]
    cat(sprintf("    summer spread (equal-BA) = %.2f pp\n", max(sv) - min(sv)))
  }
}
cat(sprintf("\nBA-specific smearing factors (%.4f-%.4f) change the regional totals by at most %.6f pp (summer: %.6f pp)\n",
            min(results_df$smear), max(results_df$smear), max(abs(smear_chk$diff)),
            max(abs(smear_chk[window == "summer", diff]))))
cat("\nPaired differences across BAs (+1 degC):\n"); print(paired, digits = 3)
cat("\nLeave-one-year-out stability (+1 degC summer, regional equal-BA means):\n"); print(stab_wide, digits = 3)
cat("\n+1 degC summer decomposition (equal-BA means; the two parts sum to the response):\n")
print(decomp_sum[delta_T == 1 & window == "summer",
                 .(region, dataset, dCDH = mean_dcdh, dHDH = mean_dhdh, cdh_part = mean_cdh_part,
                   hdh_part = mean_hdh_part, pct = mean_pct)], digits = 3)
coef_wide <- dcast(results_df[delta_T == 1], region + BA ~ dataset, value.var = "coef_cdh")
cat("\nNumber of BAs in which one product's CDH coefficient exceeds another's:\n")
print(coef_wide[, .(n_ba = .N, era5_gt_narr = sum(era5 > narr), era5_gt_merra2 = sum(era5 > merra2),
                    narr_gt_merra2 = sum(narr > merra2)), by = region])

# --- Main LaTeX table ---
fmt_ds <- c(era5 = "ERA5-Land", narr = "NARR", merra2 = "MERRA2")
fmt_rg <- c(east = "East", west = "West", ercot = "ERCOT")
tex <- c(
  "\\begin{table}[htbp]",
  "\\centering",
  paste0("\\caption{Model-implied demand sensitivity to uniform temperature perturbations. ",
         "CDH and HDH are recomputed at each grid cell after adding the perturbation to ",
         "cell-level temperatures, then population-weighted to the BA level with the same cells and weights ",
         "as the unperturbed baseline. Columns 4--7 are percentage changes in predicted demand averaged ",
         "with equal BA weights; the last column is the percentage change in the summed predicted summer ",
         "demand of the region's BAs. Summer is June--August and winter December--February, in local time; ",
         "peak hours are the top 1\\% of observed demand per BA, held fixed across products.}"),
  "\\label{tab:perturbation}",
  "\\footnotesize",
  "\\begin{tabular}{lllrrrrr}",
  "\\toprule",
  "& & & \\multicolumn{4}{c}{Equal-BA mean (\\%)} & Regional total \\\\",
  "\\cmidrule(lr){4-7}",
  "Perturbation & Region & Dataset & Summer & Winter & Peak & Annual & Summer (\\%) \\\\",
  "\\midrule"
)
for (k in PERTURBATIONS) {
  first <- TRUE
  for (r in names(SF_MAP)) for (d in DATASETS) {
    row <- summary_dt[region == r & dataset == d & delta_T == k]
    tex <- c(tex, sprintf("%s & %s & %s & %+.2f & %+.2f & %+.2f & %+.2f & %+.2f \\\\",
                          if (first) sprintf("+%d$^\\circ$C", k) else "",
                          if (d == DATASETS[1]) fmt_rg[[r]] else "", fmt_ds[[d]],
                          row$mean_summer, row$mean_winter, row$mean_peak, row$mean_annual, row$tot_summer))
    first <- FALSE
  }
  if (k < max(PERTURBATIONS)) tex <- c(tex, "\\midrule")
}
tex <- c(tex, "\\bottomrule", "\\end{tabular}", "\\end{table}")
writeLines(tex, staged(file.path(TABLE_DIR, "table_perturbation.tex")))

# --- Appendix table: paired differences and leave-one-year-out ranges (+1 degC summer) ---
fmt_pm <- function(est, se) if (is.na(se)) sprintf("%+.2f (--)", est) else sprintf("%+.2f (%.2f)", est, se)
tex2 <- c(
  "\\begin{table}[htbp]",
  "\\centering",
  paste0("\\caption{Cross-BA variation and year-refit stability of cross-product differences in the ",
         "model-implied $+1^\\circ$C summer demand response. Paired differences are means across BAs of the ",
         "BA-level difference in the predicted summer demand change (percentage points). In parentheses is a ",
         "descriptive standard error, the standard deviation of the BA-level differences divided by $\\sqrt{n}$ ",
         "(undefined for ERCOT's single BA); it summarizes variation across BAs and does not account for ",
         "model-estimation uncertainty or for dependence across BAs that share weather conditions. The last two ",
         "columns give the range of the regional mean difference across the three leave-one-year-out refits of ",
         "each model, evaluated on the full sample---a stability check, not a confidence interval. ERA5 denotes ",
         "ERA5-Land.}"),
  "\\label{tab:perturbation_stability}",
  "\\footnotesize",
  "\\setlength{\\tabcolsep}{5pt}",
  "\\begin{tabular}{lcccc}",
  "\\toprule",
  "& \\multicolumn{2}{c}{Paired difference across BAs (descriptive SE)} & \\multicolumn{2}{c}{Range across year-refits} \\\\",
  "\\cmidrule(lr){2-3} \\cmidrule(lr){4-5}",
  "Region & ERA5 $-$ NARR & ERA5 $-$ MERRA2 & ERA5 $-$ NARR & ERA5 $-$ MERRA2 \\\\",
  "\\midrule"
)
for (r in names(SF_MAP)) {
  p <- paired[region == r & metric == "pct_summer"]
  y <- stab_wide[region == r]
  tex2 <- c(tex2, sprintf("%s & %s & %s & [%+.2f, %+.2f] & [%+.2f, %+.2f] \\\\",
                          fmt_rg[[r]], fmt_pm(p$era5_minus_narr, p$se_era5_narr),
                          fmt_pm(p$era5_minus_merra2, p$se_era5_merra2),
                          min(y$era5_minus_narr), max(y$era5_minus_narr),
                          min(y$era5_minus_merra2), max(y$era5_minus_merra2)))
}
tex2 <- c(tex2, "\\bottomrule", "\\end{tabular}", "\\end{table}")
writeLines(tex2, staged(file.path(TABLE_DIR, "table_perturbation_stability.tex")))

# --- Appendix table: CDH/HDH decomposition of the +1 degC summer response ---
tex3 <- c(
  "\\begin{table}[htbp]",
  "\\centering",
  paste0("\\caption{Decomposition of the model-implied $+1^\\circ$C summer demand response into the parts due ",
         "to the cooling and heating degree-hour terms (equal-BA means). $\\Delta$CDH and $\\Delta$HDH are the mean ",
         "changes in population-weighted degree hours per summer hour; because the population weights sum to one, ",
         "$\\Delta\\text{CDH} - \\Delta\\text{HDH} = 1$ in every hour. Each part is the percentage change in predicted ",
         "summer demand when only that term is perturbed, plus half of the small interaction, so that the two parts ",
         "sum to the response in the last column (the summer column of Table~\\ref{tab:perturbation}). ",
         "Entries are rounded to two decimals, so the displayed parts may differ from the total by 0.01.}"),
  "\\label{tab:perturbation_decomposition}",
  "\\footnotesize",
  "\\begin{tabular}{llrrrrr}",
  "\\toprule",
  "& & \\multicolumn{2}{c}{Degree-hour change} & \\multicolumn{3}{c}{Demand response (\\%)} \\\\",
  "\\cmidrule(lr){3-4} \\cmidrule(lr){5-7}",
  "Region & Dataset & $\\Delta$CDH & $\\Delta$HDH & CDH term & HDH term & Total \\\\",
  "\\midrule"
)
fmt_sg <- function(x) sub("^[-+](0\\.00)$", "\\1", sprintf("%+.2f", x))   # no sign on values that round to zero
for (r in names(SF_MAP)) {
  for (d in DATASETS) {
    row <- decomp_sum[region == r & dataset == d & delta_T == 1 & window == "summer"]
    tex3 <- c(tex3, sprintf("%s & %s & %.2f & %s & %s & %s & %s \\\\",
                            if (d == DATASETS[1]) fmt_rg[[r]] else "", fmt_ds[[d]], row$mean_dcdh,
                            fmt_sg(row$mean_dhdh), fmt_sg(row$mean_cdh_part), fmt_sg(row$mean_hdh_part),
                            fmt_sg(row$mean_pct)))
  }
  if (r != tail(names(SF_MAP), 1)) tex3 <- c(tex3, "\\addlinespace")
}
tex3 <- c(tex3, "\\bottomrule", "\\end{tabular}", "\\end{table}")
writeLines(tex3, staged(file.path(TABLE_DIR, "table_perturbation_decomposition.tex")))

# --- Figure: paired dot plots by BA, ordered by cross-product spread within each region ---
library(ggplot2)
library(patchwork)

plot_df <- results_df[delta_T == 1]
plot_df[, dataset := factor(dataset, levels = DATASETS, labels = fmt_ds[DATASETS])]
plot_df[, region := factor(region, levels = names(SF_MAP), labels = fmt_rg[names(SF_MAP)])]
spread <- plot_df[, .(spread = max(pct_summer) - min(pct_summer)), by = .(region, BA)]
setorder(spread, region, -spread)
spread[, x_key := paste(region, BA)]          # region-specific key so facets order independently
plot_df[, x_key := factor(paste(region, BA), levels = spread$x_key)]

dot_panel <- function(yvar, ylab) {
  ggplot(plot_df, aes(x = x_key, y = .data[[yvar]], color = dataset)) +
    geom_hline(yintercept = 0, linetype = "dashed", alpha = 0.3) +
    geom_point(size = 2, position = position_dodge(width = 0.5)) +
    facet_grid(~region, scales = "free_x", space = "free_x") +
    scale_x_discrete(labels = function(x) sub("^.* ", "", x)) +
    scale_color_manual(values = COLORS) +   # same dataset colours as the other figures
    labs(x = "Balancing authority (ordered by cross-product spread within region)", y = ylab, color = "Dataset") +
    theme_minimal(base_size = 11) +
    theme(legend.position = "bottom", panel.grid.minor = element_blank())
}
p_combined <- dot_panel("pct_summer", "% change in summer demand (+1°C)") /
  dot_panel("pct_peak", "% change in peak-hour demand (+1°C)") +
  plot_layout(guides = "collect") & theme(legend.position = "bottom")
save_fig(staged(file.path(FIG_DIR, "fig_perturbation_sensitivity.pdf")), p_combined, width = 10, height = 8)

# --- Promote staged outputs to their final locations ---
for (f in FINAL_FILES) stopifnot(file.exists(staged(f)))
stopifnot(all(file.rename(staged(FINAL_FILES), FINAL_FILES)))
cat(sprintf("\nPromoted %d outputs from staging. Perturbation analysis complete.\n", length(FINAL_FILES)))
