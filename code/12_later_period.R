# 12_later_period.R
# Out-of-period validation: does the product ranking hold outside 2016-2018?
#
# Evaluates the Weather Model on later data that no model of the main analysis was fitted on:
# hourly demand and each product's degree hours for 2019-2020 (data/later_period/, built by
# code/later_period/ from later releases of the cleaned EIA-930 demand and from the raw
# reanalysis files, with the cells and population weights of the main analysis).
#
# Two evaluations, for every pair of products:
#   Frozen models: each BA x product Weather Model is fitted on the aligned 2016-2018 sample,
#     exactly as in the main analysis, and forecasts hourly demand in the later period. Errors
#     are reported as they are and level-adjusted, i.e. after removing each BA's mean error
#     within a year and demand release. That mean is common to all hours of a BA-year (trend
#     extrapolation, COVID-19, revisions of the reported demand: several BAs' reported demand
#     changes level after 2018, identically for every product).
#   Extended cross-validation: the leave-one-year-out cross-validation of the main analysis on
#     the sample extended by the later period (folds 2016, ..., 2020). The new folds are 2019
#     and 2020.
# Windows: "primary" = 2019-01-01 to 2020-06-30 in local time (demand from one release, cleaned
#   with the method of the main analysis's release); "extended" = to 2020-12-31 (the second half
#   of 2020 comes from the 2025 release, which cleans seven large BAs by subregion).
# Diebold-Mariano tests use weekly mean loss differentials, as in 04_diebold_mariano.R.
#
# Gates (the script stops if one fails):
#   1. the local-time and trend columns built here equal those of the analysis sample;
#   2. each later-period product's hour-to-hour temperature changes line up with ERA5-Land's
#      at lag 0 (regional means, as in 01_load_data.R);
#   3. the cross-validation code restricted to 2016-2018 reproduces cv_results_all.csv (03).
#
# Prerequisites: 01b, 03, 04. Reads data/later_period/*.RDS (see data/README.md).
# Outputs: tables/later_*.csv and tables/table_later_period.tex; the hourly residuals go to
# output/intermediate/ (not tracked).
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
library(parallel)
N_CORES <- max(1, detectCores() - 2)
options(width = 220)

PRODUCTS <- LATER_PRODUCTS
LABEL    <- c(era5 = "ERA5-Land", narr = "NARR", merra2 = "MERRA2")
REGIONS  <- c("east", "west", "ercot")
PAIRS    <- Filter(function(pr) all(pr %in% PRODUCTS), list(c("era5", "narr"), c("era5", "merra2"), c("narr", "merra2")))
WINDOWS  <- c("primary", "extended")
EPOCH    <- as.POSIXct("2016-01-01", tz = "UTC")
INT_DIR  <- file.path(OUT_DIR, "intermediate")
dir.create(INT_DIR, showWarnings = FALSE)

stopifnot(file.exists(unlist(LATER_FILES)))
ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))
wx  <- lapply(setNames(PRODUCTS, PRODUCTS), function(p) readRDS(LATER_FILES[[p]]))
dem <- readRDS(LATER_FILES$demand)
cat(sprintf("Later-period inputs: demand %s to %s; products %s\n", format(min(dem$date_time)), format(max(dem$date_time)),
            paste(LABEL[PRODUCTS], collapse = ", ")))

# mclapply returns try-error objects when a worker fails; stop instead of binding them
par_rbind <- function(X, FUN) {
  res <- mclapply(X, FUN, mc.cores = N_CORES)
  bad <- vapply(res, inherits, logical(1), what = "try-error")
  if (any(bad)) stop("worker failed: ", conditionMessage(attr(res[[which(bad)[1]]], "condition")))
  rbindlist(res)
}

# ------------------------------------------------------------
# Local time and trend, as in the analysis sample
# ------------------------------------------------------------
# Time zone of each consolidated region: that of the original preprocessing, with West BA 1
# (El Paso Electric) in Mountain time as in 01_load_data.R
TZ <- rbind(
  unique(readRDS(DATA_PATHS$demand_east)[, .(region = "east", sf_id = as.integer(sf_id), tz = as.character(tzname))]),
  unique(readRDS(DATA_PATHS$demand_west)[, .(region = "west", sf_id = as.integer(sf_id), tz = as.character(tzname))]),
  data.table(region = "ercot", sf_id = 1L, tz = "America/Chicago"))
TZ[region == "west" & sf_id == 1, tz := "America/Denver"]
stopifnot(nrow(TZ) == 31, !anyDuplicated(TZ[, .(region, sf_id)]))

# Calendar columns from UTC with the definitions of the sample (set_local_time in functions.R):
# weekdaynum 1 = Monday ... 7 = Sunday, yhour = (yday - 1) * 24 + hour
local_calendar <- function(date_time, tz) {
  lt <- as.POSIXlt(date_time, tz = tz)
  data.table(year = lt$year + 1900, month = lt$mon + 1, yday = lt$yday + 1, hour = lt$hour,
             weekdaynum = ifelse(lt$wday == 0, 7, lt$wday), yhour = lt$yday * 24 + lt$hour)
}

# Gate 1: applied to the sample's own UTC hours, local_calendar() returns the sample's calendar
# columns, and trend1 is the hour count since EPOCH plus a constant per BA (continued below)
SAMPLE <- rbindlist(lapply(REGIONS, function(reg) rbindlist(lapply(PRODUCTS, function(p)
  rbindlist(lapply(sort(unique(ALL_DATA[[reg]][[p]]$sf_id)), function(id) {
    o <- ALL_DATA[[reg]][[p]][sf_id == id]
    cal <- local_calendar(o$date_time, TZ[region == reg & sf_id == as.integer(id), tz])
    off <- unique(o$trend1 - as.numeric(difftime(o$date_time, EPOCH, units = "hours")))
    data.table(region = reg, product = p, sf_id = as.integer(id), n_offsets = length(off), offset = off[1],
               calendar_same = all(vapply(names(cal), function(col) all(cal[[col]] == o[[col]]), logical(1))))
  }))))))
stopifnot(nrow(SAMPLE) == 31 * length(PRODUCTS), SAMPLE$calendar_same, SAMPLE$n_offsets == 1)
cat(sprintf("Gate 1 passed: calendar and trend columns reproduce the sample's in %d BA-product series\n", nrow(SAMPLE)))

# ------------------------------------------------------------
# Later-period panel: demand + each product's degree hours, local calendar, continued trend
# ------------------------------------------------------------
build_panel <- function(reg, p) {
  m <- merge(dem[region == reg, .(sf_id, date_time, demand, source)],
             wx[[p]][region == reg, .(sf_id, date_time, temp, cdh_18, hdh_18)], by = c("sf_id", "date_time"))
  m <- rbindlist(lapply(split(m, by = "sf_id"), function(x)
    cbind(x, local_calendar(x$date_time, TZ[region == reg & sf_id == x$sf_id[1], tz]))))
  m[SAMPLE[region == reg & product == p], on = "sf_id",
    trend1 := as.numeric(difftime(date_time, EPOCH, units = "hours")) + i.offset]
  m <- m[year %in% LATER_YEARS]
  stopifnot(!anyNA(m))
  setkey(m, sf_id, date_time)
  m[]
}
later <- lapply(setNames(REGIONS, REGIONS), function(reg) {
  p <- lapply(setNames(PRODUCTS, PRODUCTS), build_panel, reg = reg)
  keys <- Reduce(fintersect, lapply(p, function(x) x[, .(sf_id, date_time)]))   # hours present in every product
  p <- lapply(p, function(x) { x <- x[keys, on = c("sf_id", "date_time"), nomatch = 0]; setkey(x, sf_id, date_time); x })
  for (x in p) stopifnot(identical(x[, .(sf_id, date_time, demand)], p[[1]][, .(sf_id, date_time, demand)]))
  p
})
BAS <- rbindlist(lapply(REGIONS, function(reg) data.table(region = reg, sf_id = sort(unique(later[[reg]][[1]]$sf_id)))))
stopifnot(nrow(BAS) == 31)
in_window <- function(d, window) if (window == "primary") d$year == 2019 | (d$year == 2020 & d$month <= 6) else rep(TRUE, nrow(d))
cat(sprintf("Later-period panel: %d BA-hours per product (%d in the primary window), %s to %s UTC\n",
            sum(sapply(later, function(p) nrow(p[[1]]))), sum(sapply(later, function(p) sum(in_window(p[[1]], "primary")))),
            format(min(later$east[[1]]$date_time)), format(max(later$east[[1]]$date_time))))

# Gate 2: timing. Correlation of each product's hour-to-hour temperature changes with ERA5-Land's
# at lags -2..2 h (a product stored one hour late peaks at +1)
lag_peak <- rbindlist(lapply(setdiff(PRODUCTS, "era5"), function(p) rbindlist(lapply(REGIONS, function(reg) {
  m <- merge(later[[reg]]$era5[, .(sf_id, date_time, t_ref = temp)], later[[reg]][[p]][, .(sf_id, date_time, t = temp)],
             by = c("sf_id", "date_time"))
  m[, {
    a <- diff(t); b <- diff(t_ref); n <- length(a)
    r <- sapply(-2:2, function(k) if (k >= 0) cor(a[(1 + k):n], b[1:(n - k)]) else cor(a[1:(n + k)], b[(1 - k):n]))
    .(product = p, region = reg, best_lag = (-2:2)[which.max(r)], r_lag_minus2 = r[1], r_lag_minus1 = r[2], r_lag0 = r[3],
      r_lag_plus1 = r[4], r_lag_plus2 = r[5])
  }, by = sf_id]
}))))
fwrite(lag_peak, file.path(TABLE_DIR, "later_timing_check.csv"))
lag_reg <- lag_peak[, .(bas = .N, bas_peak_lag0 = sum(best_lag == 0),
                        mean_peak_lag = (-2:2)[which.max(c(mean(r_lag_minus2), mean(r_lag_minus1), mean(r_lag0), mean(r_lag_plus1), mean(r_lag_plus2)))]),
                    by = .(product, region)]
print(lag_reg)
stopifnot(lag_reg$mean_peak_lag == 0)
cat("Gate 2 passed: every later-period product lines up with ERA5-Land at lag 0\n")

# Mean temperature and degree hours by product and local year, sample and later period (BA means averaged)
by_year <- rbindlist(lapply(REGIONS, function(reg) rbindlist(lapply(PRODUCTS, function(p)
  rbind(ALL_DATA[[reg]][[p]][, .(sf_id = as.integer(sf_id), year, temp, cdh_18, hdh_18)],
        later[[reg]][[p]][, .(sf_id, year, temp, cdh_18, hdh_18)])[
    , .(temp = mean(temp), cdh_18 = mean(cdh_18), hdh_18 = mean(hdh_18), hours = .N), by = .(sf_id, year)][
    , .(region = reg, product = p, n_ba = .N, temp = mean(temp), cdh_18 = mean(cdh_18), hdh_18 = mean(hdh_18), hours = sum(hours)), by = year]))))
fwrite(by_year[order(region, product, year)], file.path(TABLE_DIR, "later_weather_by_year.csv"))

# ------------------------------------------------------------
# Frozen models: fitted on 2016-2018, forecasting the later period
# ------------------------------------------------------------
cat("\n=== Frozen 2016-2018 models forecast the later period ===\n")
MODELS <- c(PRODUCTS, "baseline")   # baseline: no weather terms (demand and calendar are identical across products)
frozen <- par_rbind(seq_len(nrow(BAS)), function(j) {
  reg <- BAS$region[j]; id <- BAS$sf_id[j]
  rbindlist(lapply(MODELS, function(mod) {
    p <- if (mod == "baseline") PRODUCTS[1] else mod
    fit <- lm(if (mod == "baseline") BASELINE_FORMULA else WEATHER_FORMULA, data = ALL_DATA[[reg]][[p]][sf_id == id])
    test <- later[[reg]][[p]][sf_id == id]
    data.table(region = reg, sf_id = id, model = mod, date_time = test$date_time, year = test$year, month = test$month,
               week = test$year * 100 + (test$yday - 1) %/% 7, source = test$source, log_demand = log(test$demand),
               resid = log(test$demand) - predict(fit, test),
               trend_pct_per_year = 100 * 8766 * coef(fit)[["trend1"]])   # fitted trend, % per year
  }))
})
stopifnot(!anyNA(frozen$resid))
frozen[, primary := year == 2019 | (year == 2020 & month <= 6)]
# Level adjustment within each evaluation window: mean error per BA, model, year and demand release removed
fz <- list(primary = frozen[primary == TRUE], extended = copy(frozen))
for (w in WINDOWS) fz[[w]][, resid_adj := resid - mean(resid), by = .(region, sf_id, model, year, source)]
# Sub-periods of the two windows (the adjustment is within year and release, so it carries over)
fz[["2019"]] <- fz$primary[year == 2019]; fz[["2020 H1"]] <- fz$primary[year == 2020]; fz[["2020 H2"]] <- fz$extended[primary == FALSE]
FZ_WINDOWS <- names(fz)
saveRDS(fz, file.path(INT_DIR, "later_frozen_residuals.RDS"))

fz_metrics <- function(d, label) d[, .(window = label, hours = .N, bias = mean(resid), rmse = sqrt(mean(resid^2)),
                                       rmse_adj = sqrt(mean(resid_adj^2)),
                                       r2 = 1 - sum(resid^2) / sum((log_demand - mean(log_demand))^2),
                                       trend_pct_per_year = trend_pct_per_year[1]), by = .(region, sf_id, model)]
frozen_ba <- rbindlist(lapply(FZ_WINDOWS, function(w) fz_metrics(fz[[w]], w)))
fwrite(frozen_ba, file.path(TABLE_DIR, "later_frozen_by_ba.csv"))
# Regional means: mean log error, the percentage by which predicted demand exceeds actual on average,
# RMSE, the share of the mean squared error due to the BA-year mean errors, and the fitted trend
frozen_reg <- frozen_ba[, .(n_ba = .N, bias = mean(bias), overprediction_pct = 100 * (exp(-mean(bias)) - 1), rmse = mean(rmse),
                            rmse_adj = mean(rmse_adj), level_share_of_mse = 1 - mean(rmse_adj^2) / mean(rmse^2),
                            trend_pct_per_year = mean(trend_pct_per_year), n_ba_overpredicted = sum(bias < 0)),
                        by = .(window, region, model)]
fwrite(frozen_reg, file.path(TABLE_DIR, "later_frozen_summary.csv"))

# Year-on-year change in mean log demand by BA and half-year (local time), sample and later period:
# shows where reported demand changes level after 2018
dem_half <- rbindlist(lapply(REGIONS, function(reg)
  rbind(ALL_DATA[[reg]][[PRODUCTS[1]]][, .(sf_id = as.integer(sf_id), year, month, demand)],
        later[[reg]][[PRODUCTS[1]]][, .(sf_id, year, month, demand)])[
    , .(region = reg, mean_log_demand = mean(log(demand)), hours = .N), by = .(sf_id, year, half = ifelse(month <= 6, "H1", "H2"))]))
setkey(dem_half, region, sf_id, half, year)
dem_half[, change_pct := 100 * (mean_log_demand - shift(mean_log_demand)), by = .(region, sf_id, half)]
fwrite(dem_half[, .(region, sf_id, year, half, hours, mean_log_demand, change_pct)], file.path(TABLE_DIR, "later_demand_changes.csv"))

# Diebold-Mariano test of one BA and pair on weekly mean loss differentials (negative = first product better)
dm_pair <- function(d, pr, col) {
  x <- d[model == pr[1]]; y <- d[model == pr[2]]
  stopifnot(identical(x$date_time, y$date_time))
  r <- dm_test(x[[col]], y[[col]], block = x$week)
  data.table(pair = paste(pr, collapse = " vs "), errors = if (col == "resid") "as they are" else "level-adjusted",
             dm_stat = r$test_stat, p_value = r$p_value, loss_diff = r$mean_loss_diff)
}
frozen_dm <- rbindlist(lapply(FZ_WINDOWS, function(w) rbindlist(lapply(seq_len(nrow(BAS)), function(j) {
  d <- fz[[w]][region == BAS$region[j] & sf_id == BAS$sf_id[j]]
  rbindlist(lapply(PAIRS, function(pr) rbind(dm_pair(d, pr, "resid"), dm_pair(d, pr, "resid_adj"))))[
    , `:=`(window = w, region = BAS$region[j], sf_id = BAS$sf_id[j])]
}))))
fwrite(frozen_dm, file.path(TABLE_DIR, "later_frozen_dm.csv"))

# ------------------------------------------------------------
# Extended leave-one-year-out cross-validation
# ------------------------------------------------------------
cat("\n=== Leave-one-year-out cross-validation on the extended sample ===\n")
COLS <- c("sf_id", "date_time", "demand", "year", "month", "yday", "hour", "yhour", "weekdaynum", "trend1", "cdh_18", "hdh_18")
cv_resid <- function(d) rbindlist(lapply(sort(unique(d$year)), function(yr) {
  test <- d[year == yr]
  fit  <- lm(WEATHER_FORMULA, data = d[year != yr])
  data.table(year = yr, month = test$month, date_time = test$date_time, week = yr * 100 + (test$yday - 1) %/% 7,
             log_demand = log(test$demand), resid = log(test$demand) - predict(fit, test))
}))
fold_metrics <- function(r) r[, .(hours = .N, rmse = sqrt(mean(resid^2)),
                                  r2 = 1 - sum(resid^2) / sum((log_demand - mean(log_demand))^2)), by = year]

# Gate 3: on the 2016-2018 sample alone, this code reproduces the fold-averaged results of 03
grid0 <- CJ(j = seq_len(nrow(BAS)), p = PRODUCTS)
cv0 <- par_rbind(seq_len(nrow(grid0)), function(k) {
  reg <- BAS$region[grid0$j[k]]; id <- BAS$sf_id[grid0$j[k]]; p <- grid0$p[k]
  fold_metrics(cv_resid(ALL_DATA[[reg]][[p]][sf_id == id, ..COLS]))[, .(region = reg, BA = id, dataset = p, rmse = mean(rmse), r2 = mean(r2))]
})
main_cv <- fread(file.path(TABLE_DIR, "cv_results_all.csv"))
g3 <- merge(cv0, main_cv[, .(region, BA, dataset, weather_test_RMSE, weather_test_R2)], by = c("region", "BA", "dataset"))
stopifnot(nrow(g3) == nrow(cv0), max(abs(g3$rmse - g3$weather_test_RMSE)) < 1e-10, max(abs(g3$r2 - g3$weather_test_R2)) < 1e-10)
cat(sprintf("Gate 3 passed: restricted to 2016-2018, the cross-validation reproduces cv_results_all.csv (max |RMSE difference| %.1e)\n",
            max(abs(g3$rmse - g3$weather_test_RMSE))))

grid <- CJ(j = seq_len(nrow(BAS)), p = PRODUCTS, window = WINDOWS)
cv <- par_rbind(seq_len(nrow(grid)), function(k) {
  reg <- BAS$region[grid$j[k]]; id <- BAS$sf_id[grid$j[k]]; p <- grid$p[k]; w <- grid$window[k]
  x <- later[[reg]][[p]][sf_id == id]
  d <- rbind(ALL_DATA[[reg]][[p]][sf_id == id, ..COLS], x[in_window(x, w), ..COLS])
  cv_resid(d)[, `:=`(region = reg, sf_id = id, model = p, window = w)]
})
stopifnot(!anyNA(cv$resid))
saveRDS(cv, file.path(INT_DIR, "later_cv_residuals.RDS"))

cv_fold <- cv[, .(hours = .N, rmse = sqrt(mean(resid^2)), r2 = 1 - sum(resid^2) / sum((log_demand - mean(log_demand))^2)),
              by = .(window, region, sf_id, model, year)]
cv_ba <- rbind(
  cv_fold[, .(window, region, sf_id, model, fold = as.character(year), hours, rmse, r2)],
  cv_fold[year %in% LATER_YEARS, .(fold = "mean of later folds", hours = sum(hours), rmse = mean(rmse), r2 = mean(r2)),
          by = .(window, region, sf_id, model)],
  cv_fold[, .(fold = "mean of all folds", hours = sum(hours), rmse = mean(rmse), r2 = mean(r2)), by = .(window, region, sf_id, model)])
fwrite(cv_ba, file.path(TABLE_DIR, "later_cv_by_ba.csv"))

cv_dm <- rbindlist(lapply(WINDOWS, function(w) rbindlist(lapply(c("later folds", as.character(LATER_YEARS)), function(fs)
  rbindlist(lapply(seq_len(nrow(BAS)), function(j) {
    d <- cv[window == w & region == BAS$region[j] & sf_id == BAS$sf_id[j] & (if (fs == "later folds") year %in% LATER_YEARS else year == as.integer(fs))]
    rbindlist(lapply(PAIRS, function(pr) dm_pair(d, pr, "resid")))[, `:=`(window = w, folds = fs, region = BAS$region[j], sf_id = BAS$sf_id[j])]
  }))))))
fwrite(cv_dm, file.path(TABLE_DIR, "later_cv_dm.csv"))

# Out-of-sample RMSE of the later folds by season (local months), extended window: two full years
cv[, season := get_season(month)]
cv_season <- cv[window == "extended" & year %in% LATER_YEARS, .(rmse = sqrt(mean(resid^2))), by = .(region, sf_id, model, season)]
fwrite(cv_season, file.path(TABLE_DIR, "later_cv_seasonal.csv"))

# ------------------------------------------------------------
# Summary by pair of products
# ------------------------------------------------------------
# rmse: region, sf_id, model, rmse (one row per BA and product); dm: region, sf_id, loss_diff, p_value
# (loss_diff < 0: the first product of the pair has the lower squared errors), or NULL
pair_row <- function(pr, evaluation, window, rmse, dm = NULL, bas = BAS) {
  r <- dcast(rmse[model %in% pr], region + sf_id ~ model, value.var = "rmse")[bas, on = c("region", "sf_id"), nomatch = 0]
  setnames(r, pr, c("first", "second"))
  stopifnot(nrow(r) == nrow(bas), !anyNA(r))
  if (is.null(dm)) dm <- r[, .(region, sf_id, loss_diff = NA_real_, p_value = NA_real_)]
  r <- merge(r, dm[, .(region, sf_id, loss_diff, p_value)], by = c("region", "sf_id"))
  stopifnot(nrow(r) == nrow(bas))
  s <- r[, .(lower = sum(first < second), pct = 100 * (mean(first) / mean(second) - 1),
             sig1 = sum(loss_diff < 0 & p_value < 0.05), sig2 = sum(loss_diff > 0 & p_value < 0.05)), by = region]
  g <- function(reg, col) s[region == reg][[col]]
  data.table(pair = paste(pr, collapse = " vs "), evaluation = evaluation, window = window, n_ba = nrow(r),
             first_lower_rmse = sum(s$lower), lower_east = g("east", "lower"), lower_west = g("west", "lower"), lower_ercot = g("ercot", "lower"),
             rmse_pct_east = g("east", "pct"), rmse_pct_west = g("west", "pct"), rmse_pct_ercot = g("ercot", "pct"),
             dm_first_sig = sum(s$sig1), dm_second_sig = sum(s$sig2),
             dm_first_sig_east = g("east", "sig1"), dm_first_sig_west = g("west", "sig1"), dm_first_sig_ercot = g("ercot", "sig1"),
             dm_second_sig_east = g("east", "sig2"), dm_second_sig_west = g("west", "sig2"), dm_second_sig_ercot = g("ercot", "sig2"))
}

# Main analysis, for reference: fold-averaged RMSE (03) and Diebold-Mariano tests (04)
main_rmse <- main_cv[, .(region, sf_id = BA, model = dataset, rmse = weather_test_RMSE)]
main_dm_all <- fread(file.path(TABLE_DIR, "dm_tests_all.csv"))[model == "weather"]
main_dm <- function(pr) {
  d <- main_dm_all[comparison == paste(pr, collapse = "_vs_"), .(region, sf_id = BA, loss_diff, p_value)]
  if (!nrow(d)) d <- main_dm_all[comparison == paste(rev(pr), collapse = "_vs_"), .(region, sf_id = BA, loss_diff = -loss_diff, p_value)]
  stopifnot(nrow(d) == 31)
  d
}
EVAL <- c(main = "Main analysis: cross-validation within 2016-2018",
          cv = "Extended cross-validation: new left-out folds",
          frozen = "Frozen 2016-2018 models: errors as they are",
          frozen_adj = "Frozen 2016-2018 models: level-adjusted errors")
cv_rmse <- function(w, f) cv_ba[window == w & fold == f, .(region, sf_id, model, rmse)]
frozen_rows <- function(pr, w, bas = BAS) {
  pl <- paste(pr, collapse = " vs ")
  rbind(pair_row(pr, EVAL[["frozen"]], w, frozen_ba[window == w, .(region, sf_id, model, rmse)],
                 frozen_dm[window == w & errors == "as they are" & pair == pl], bas),
        pair_row(pr, EVAL[["frozen_adj"]], w, frozen_ba[window == w, .(region, sf_id, model, rmse = rmse_adj)],
                 frozen_dm[window == w & errors == "level-adjusted" & pair == pl], bas))
}
cv_rows <- function(pr, w, bas = BAS) {
  pl <- paste(pr, collapse = " vs ")
  rbind(pair_row(pr, EVAL[["cv"]], w, cv_rmse(w, "mean of later folds"), cv_dm[window == w & folds == "later folds" & pair == pl], bas),
        rbindlist(lapply(as.character(LATER_YEARS), function(f)
          pair_row(pr, paste0(EVAL[["cv"]], ", fold ", f), w, cv_rmse(w, f), cv_dm[window == w & folds == f & pair == pl], bas))))
}
# The 2025 release, used from July 2020, omits one constituent of East BA 13 (NSB, about 0.5% of its
# demand), so the extended-window results are also given without that BA
BAS_FOOTPRINT <- BAS[!(region == "east" & sf_id == 13)]
summ <- rbindlist(lapply(PAIRS, function(pr) rbind(
  pair_row(pr, EVAL[["main"]], "2016-2018", main_rmse, main_dm(pr)),
  frozen_rows(pr, "primary"), frozen_rows(pr, "2019"), frozen_rows(pr, "2020 H1"), cv_rows(pr, "primary"),
  frozen_rows(pr, "extended"), frozen_rows(pr, "2020 H2"), cv_rows(pr, "extended"),
  frozen_rows(pr, "extended", BAS_FOOTPRINT)[, window := "extended, without East BA 13"],
  cv_rows(pr, "extended", BAS_FOOTPRINT)[, window := "extended, without East BA 13"])))
fwrite(summ, file.path(TABLE_DIR, "later_summary.csv"))

# ------------------------------------------------------------
# LaTeX table (primary window)
# ------------------------------------------------------------
num <- function(x, digits = 1) sub("^-", "$-$", formatC(x, format = "f", digits = digits))
ROW_LABEL <- c("Main analysis, 2016--2018",
               "Forecasts of the 2016--2018 models",
               "\\quad 2019 only",
               "\\quad level-adjusted errors (ex post)",
               "Extended cross-validation, new folds")
tex <- c(
  "\\begin{table}[htbp]", "\\centering",
  paste0("\\caption{Out-of-period validation of the Weather Model on January 2019--June 2020. In each panel, the first row repeats the ",
         "cross-validation of the main analysis for reference. The second row reports the forecasts of the models fitted on 2016--2018, ",
         "with their coefficients held fixed and the errors as they are; the third restricts them to 2019; the fourth removes each BA's ",
         "mean forecast error within each calendar year, an ex post diagnostic that uses the realized demand of that year. The last row ",
         "reports the two new left-out folds (2019 and January--June 2020) of the leave-one-year-out cross-validation on the extended ",
         "sample, with the RMSE averaged over the folds. ``Lower RMSE'' is the number of BAs (of 31) in which the first product of the pair has the ",
         "lower log-demand RMSE. The RMSE difference is the first product's RMSE relative to the second's, from regional means ",
         "across BAs. The last two columns count the BAs in which a Diebold-Mariano test on weekly mean loss differentials is ",
         "significant at the 5\\% level in favor of the first and of the second product.}"),
  "\\label{tab:later_period}", "\\small",
  "\\begin{tabular}{lcccccc}", "\\toprule",
  " & Lower & \\multicolumn{3}{c}{RMSE difference (\\%)} & \\multicolumn{2}{c}{Signif.\\ (BAs)} \\\\",
  "\\cmidrule(lr){3-5} \\cmidrule(lr){6-7}",
  "Evaluation & RMSE & East & West & ERCOT & First & Second \\\\", "\\midrule")
for (k in seq_along(PAIRS)) {
  pl <- paste(PAIRS[[k]], collapse = " vs ")
  rows <- rbind(summ[pair == pl & window == "2016-2018"],
                summ[pair == pl & window == "primary" & evaluation == EVAL[["frozen"]]],
                summ[pair == pl & window == "2019" & evaluation == EVAL[["frozen"]]],
                summ[pair == pl & window == "primary" & evaluation == EVAL[["frozen_adj"]]],
                summ[pair == pl & window == "primary" & evaluation == EVAL[["cv"]]])
  stopifnot(nrow(rows) == 5)
  tex <- c(tex, sprintf("\\multicolumn{7}{l}{\\textit{%s vs.\\ %s}} \\\\", LABEL[[PAIRS[[k]][1]]], LABEL[[PAIRS[[k]][2]]]),
           sprintf("%s & %d & %s & %s & %s & %d & %d \\\\", ROW_LABEL, rows$first_lower_rmse, num(rows$rmse_pct_east),
                   num(rows$rmse_pct_west), num(rows$rmse_pct_ercot), rows$dm_first_sig, rows$dm_second_sig),
           if (k < length(PAIRS)) "\\midrule")
}
tex <- c(tex, "\\bottomrule", "\\end{tabular}", "\\end{table}")
writeLines(tex, file.path(TABLE_DIR, "table_later_period.tex"))

# ------------------------------------------------------------
# Console summary: the numbers quoted in the paper
# ------------------------------------------------------------
cat("\n--- Summary by pair (later_summary.csv) ---\n")
print(summ[, .(pair, evaluation, window, first_lower_rmse, east = lower_east, west = lower_west, ercot = lower_ercot,
               pct_east = round(rmse_pct_east, 1), pct_west = round(rmse_pct_west, 1), pct_ercot = round(rmse_pct_ercot, 1),
               dm_first_sig, dm_second_sig)], nrows = 200)

cat("\n--- Frozen models, regional means (later_frozen_summary.csv) ---\n")
print(frozen_reg[order(window, region, model), .(window, region, model, bias = round(bias, 4), overprediction_pct = round(overprediction_pct, 1),
                                                 rmse = round(rmse, 4), rmse_adj = round(rmse_adj, 4),
                                                 level_share_of_mse = round(level_share_of_mse, 2),
                                                 trend_pct_per_year = round(trend_pct_per_year, 3), n_ba_overpredicted)], nrows = 100)

cat("\n--- BAs whose mean log demand changes by 9% or more against the same half of the year before, 2019-2020 (later_demand_changes.csv) ---\n")
print(dem_half[year %in% LATER_YEARS & abs(change_pct) >= 9, .(region, sf_id, year, half, change_pct = round(change_pct, 1))])

cat("\n--- Frozen models, primary window: BAs where the second product of a pair is significantly better with errors as they are ---\n")
sig2 <- frozen_dm[window == "primary" & errors == "as they are" & loss_diff > 0 & p_value < 0.05, .(pair, region, sf_id)]
print(dcast(merge(frozen_dm[window == "primary"], sig2, by = c("pair", "region", "sf_id")),
            pair + region + sf_id ~ errors, value.var = c("dm_stat", "p_value"))[, lapply(.SD, function(v) if (is.numeric(v)) round(v, 3) else v)])

cat("\n--- BA-level RMSE gap (first vs second product, %): main analysis vs the new left-out folds (primary window) ---\n")
for (pr in PAIRS) {
  gap <- function(x) dcast(x[model %in% pr], region + sf_id ~ model, value.var = "rmse")[, .(region, sf_id, gap = 100 * (get(pr[1]) / get(pr[2]) - 1))]
  m <- merge(gap(main_rmse), gap(cv_rmse("primary", "mean of later folds")), by = c("region", "sf_id"), suffixes = c("_main", "_later"))
  cat(sprintf("  %s vs %s: correlation across the 31 BAs %.3f; same sign in %d BAs\n", LABEL[[pr[1]]], LABEL[[pr[2]]],
              cor(m$gap_main, m$gap_later), sum(sign(m$gap_main) == sign(m$gap_later))))
}

cat("\n--- Later folds by season, extended window (regional mean RMSE; BAs where the first product is lower) ---\n")
for (pr in PAIRS) {
  s <- dcast(cv_season[model %in% pr], region + sf_id + season ~ model, value.var = "rmse")
  print(s[, .(pair = paste(LABEL[pr], collapse = " vs "), pct = round(100 * (mean(get(pr[1])) / mean(get(pr[2])) - 1), 1),
              first_lower = sum(get(pr[1]) < get(pr[2])), n = .N), by = .(region, season)][order(region, season)])
}

cat("\n--- Mean temperature by product and local year (later_weather_by_year.csv) ---\n")
print(dcast(by_year, region + product ~ year, value.var = "temp")[, lapply(.SD, function(v) if (is.numeric(v)) round(v, 2) else v)])

cat("\nOut-of-period validation complete. Tables saved to", TABLE_DIR, "\n")
