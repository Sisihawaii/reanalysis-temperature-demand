# 08c_common_mask.R
# Are the cross-product results driven by imputed demand hours?
#
# The cleaned EIA-930 demand of Ruggles et al. (2020) replaces hours flagged as missing or
# anomalous (`category` != "OKAY") by imputed values. For every region-hour of the 2016-2018
# sample this script counts the constituent balancing authorities whose demand was imputed in
# that hour and the share of the region's demand they contribute, then compares the products on
#   strict mask: hours in which no constituent is imputed;
#   loose mask:  hours in which imputed constituents contribute at most 1% of the region's demand;
# in two ways: (a) the held-out residuals of the main analysis (leave-one-year-out, Weather
# Model) evaluated on the masked hours only; (b) the models re-estimated and evaluated on the
# strict-mask hours only. RMSE is fold-averaged as in script 03 (so that the all-hours rows
# reproduce cv_results_all.csv); Diebold-Mariano tests use weekly blocks as in script 04.
#
# Reads output/all_data_aligned.RDS (01b), output/tables/ba_mapping.csv (00b) and the
# release_2019_Oct files of the cleaned demand under data/later_period_raw/demand/v1.2/
# (downloaded by code/later_period/1_download_public.sh). Without that release the script
# writes a note and exits, so that run_all.sh can continue from the Zenodo archive alone.
# Writes output/tables/common_mask_hours.csv, common_mask_by_ba.csv, common_mask_summary.csv.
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

LOOSE_SHARE <- 0.01
R2019 <- file.path(LATER_RAW_DIR, "demand", "v1.2", "truggles-EIA_Cleaned_Hourly_Electricity_Demand_Data-70708f9",
                   "data", "release_2019_Oct", "balancing_authorities")
if (!dir.exists(R2019)) {
  cat("release_2019_Oct of the cleaned EIA-930 demand not found under", LATER_RAW_DIR,
      "\n(run code/later_period/1_download_public.sh); the common-mask check is skipped.\n")
  quit(save = "no", status = 0)
}

# --- Constituents of each region (as in code/later_period/2_build_demand.R) ---
ba_map <- fread(file.path(TABLE_DIR, "ba_mapping.csv"))
ba_map <- ba_map[, .(ba = trimws(unlist(strsplit(ba_codes, ",")))), by = .(region = tolower(IC), sf_id)]
ba_map <- rbind(ba_map, data.table(region = "ercot", sf_id = 1L, ba = "ERCO"))
files <- file.path(R2019, paste0(unique(ba_map$ba), ".csv"))
# Generation-only constituents (YAD, SEPA, EEI, OVEC, SEC, HGMA, DEAA, GRIF, GRMA, GWA, WWA, GRID)
# report no demand and have no file in the release; 2_build_demand.R reproduces the sample without them
cat(sprintf("Constituents without a demand file (generation-only): %s\n",
            paste(sub("\\.csv$", "", basename(files[!file.exists(files)])), collapse = " ")))
files <- files[file.exists(files)]

flags <- rbindlist(lapply(files, function(f) {
  d <- fread(f, select = c("date_time", "category", "cleaned demand (MW)"),
             col.names = c("date_time", "category", "value"))
  d[, ba := sub("\\.csv$", "", basename(f))]
  d
}))
if (!inherits(flags$date_time, "POSIXct")) flags[, date_time := as.POSIXct(date_time, format = "%Y-%m-%d %H:%M:%S", tz = "UTC")]
attr(flags$date_time, "tzone") <- "UTC"
flags <- flags[date_time >= as.POSIXct("2016-01-01", tz = "UTC") & date_time < as.POSIXct("2019-01-01", tz = "UTC")]
stopifnot(!anyNA(flags$date_time), !anyNA(flags$value))
cat("Categories of the constituent BA-hours, 2016-2018:\n")
print(flags[, .N, by = category][order(-N)])

flags <- flags[ba_map, on = "ba", nomatch = 0, allow.cartesian = TRUE]
mask <- flags[, .(n_ba = .N, n_imputed = sum(category != "OKAY"),
                  imputed_share = sum(value[category != "OKAY"]) / sum(value)),
              by = .(region, sf_id, date_time)]
mask[, `:=`(strict = n_imputed == 0, loose = imputed_share <= LOOSE_SHARE)]
setkey(mask, region, sf_id, date_time)

# --- Aligned sample ---
ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))
PRODUCTS <- c("era5", "narr", "merra2")
for (reg in names(ALL_DATA)) for (p in PRODUCTS) {
  if (!"sf_id" %in% names(ALL_DATA[[reg]][[p]])) ALL_DATA[[reg]][[p]][, sf_id := 1L]
  ALL_DATA[[reg]][[p]][, sf_id := as.integer(sf_id)]
  setorder(ALL_DATA[[reg]][[p]], sf_id, date_time)
}

# Held-out residuals with their time stamps, year and week (as heldout_resid in functions.R)
heldout_resid_dt <- function(ba_data, formula, years = YEARS) {
  rbindlist(lapply(years, function(yr) {
    test <- ba_data[year == yr]
    fit  <- lm(formula, data = ba_data[year != yr])
    data.table(date_time = test$date_time, year = yr, resid = log(test$demand) - predict(fit, test),
               week = yr * 100 + (test$yday - 1) %/% 7)
  }))
}
fold_rmse <- function(r, sel) mean(r[sel, sqrt(mean(resid^2)), by = year]$V1)   # mean of the fold RMSEs, as cv_r2_one_ba

hours_out <- list(); by_ba <- list()
for (reg in names(ALL_DATA)) {
  n_ba <- ALL_DATA[[reg]]$era5[, uniqueN(sf_id)]
  for (i in seq_len(n_ba)) {
    ba <- lapply(PRODUCTS, function(p) ALL_DATA[[reg]][[p]][sf_id == i])
    names(ba) <- PRODUCTS
    stopifnot(identical(ba$era5$date_time, ba$narr$date_time), identical(ba$era5$date_time, ba$merra2$date_time))
    m <- mask[.(reg, i, ba$era5$date_time)]
    stopifnot(!anyNA(m$n_ba))   # every sample hour has a flag record
    hours_out[[length(hours_out) + 1]] <- m[, .(region = reg, sf_id = i, hours = .N, n_constituents = n_ba[1],
                                                share_hours_imputed_any = mean(!strict), share_hours_dropped_loose = mean(!loose),
                                                mean_imputed_demand_share = mean(imputed_share))]
    # (a) main-analysis residuals, evaluated on masked hours
    res <- lapply(ba, heldout_resid_dt, formula = WEATHER_FORMULA)
    stopifnot(identical(res$era5$date_time, ba$era5$date_time))
    # (b) re-estimated on strict-mask hours
    res_b <- lapply(ba, function(d) heldout_resid_dt(d[m$strict], WEATHER_FORMULA))
    one <- function(r, sel, label) {
      rm_ <- sapply(r, fold_rmse, sel = sel)
      dm  <- function(a, b) dm_test(r[[a]]$resid[sel], r[[b]]$resid[sel], block = r[[a]]$week[sel])
      d1 <- dm("era5", "narr"); d2 <- dm("era5", "merra2"); d3 <- dm("narr", "merra2")
      data.table(region = reg, sf_id = i, evaluation = label, hours = sum(sel),
                 rmse_era5 = rm_[["era5"]], rmse_narr = rm_[["narr"]], rmse_merra2 = rm_[["merra2"]],
                 pct_era5_vs_narr = 100 * (rm_[["era5"]] / rm_[["narr"]] - 1),
                 pct_era5_vs_merra2 = 100 * (rm_[["era5"]] / rm_[["merra2"]] - 1),
                 pct_narr_vs_merra2 = 100 * (rm_[["narr"]] / rm_[["merra2"]] - 1),
                 dm_era5_narr = d1$test_stat, p_era5_narr = d1$p_value,
                 dm_era5_merra2 = d2$test_stat, p_era5_merra2 = d2$p_value,
                 dm_narr_merra2 = d3$test_stat, p_narr_merra2 = d3$p_value)
    }
    by_ba[[length(by_ba) + 1]] <- rbind(
      one(res, rep(TRUE, nrow(m)), "all hours (main analysis)"),
      one(res, m$strict, "strict mask, main residuals"),
      one(res, m$loose, "loose mask, main residuals"),
      one(res_b, rep(TRUE, sum(m$strict)), "strict mask, re-estimated"))
    cat(sprintf("  %s BA %2d: %5.1f%% of hours have an imputed constituent; ERA5-Land vs NARR %+5.1f%% (all) %+5.1f%% (strict) %+5.1f%% (re-estimated)\n",
                reg, i, 100 * mean(!m$strict), by_ba[[length(by_ba)]]$pct_era5_vs_narr[1],
                by_ba[[length(by_ba)]]$pct_era5_vs_narr[2], by_ba[[length(by_ba)]]$pct_era5_vs_narr[4]))
  }
}
hours_out <- rbindlist(hours_out); by_ba <- rbindlist(by_ba)

# The all-hours rows must reproduce the fold-averaged RMSE of script 03
cv <- fread(file.path(TABLE_DIR, "cv_results_all.csv"))[, .(region, sf_id = BA, dataset, rmse = weather_test_RMSE)]
chk <- merge(melt(by_ba[evaluation == "all hours (main analysis)", .(region, sf_id, era5 = rmse_era5, narr = rmse_narr, merra2 = rmse_merra2)],
                  id.vars = c("region", "sf_id"), variable.name = "dataset", value.name = "rmse_here"),
             cv, by = c("region", "sf_id", "dataset"))
cat(sprintf("\nAll-hours RMSE vs cv_results_all.csv: %d BA-products compared, max |difference| = %.2g\n",
            nrow(chk), max(abs(chk$rmse_here - chk$rmse))))
stopifnot(nrow(chk) == 93, max(abs(chk$rmse_here - chk$rmse)) < 1e-10)

fwrite(hours_out, file.path(TABLE_DIR, "common_mask_hours.csv"))
fwrite(by_ba, file.path(TABLE_DIR, "common_mask_by_ba.csv"))

# --- Summary by region and evaluation ---
by_ba[, evaluation := factor(evaluation, levels = unique(evaluation))]
summ <- by_ba[, .(n_ba = .N, hours_mean = mean(hours),
                  mean_rmse_era5 = mean(rmse_era5), mean_rmse_narr = mean(rmse_narr), mean_rmse_merra2 = mean(rmse_merra2),
                  pct_era5_vs_narr_regmean = 100 * (mean(rmse_era5) / mean(rmse_narr) - 1),
                  pct_era5_vs_merra2_regmean = 100 * (mean(rmse_era5) / mean(rmse_merra2) - 1),
                  pct_narr_vs_merra2_regmean = 100 * (mean(rmse_narr) / mean(rmse_merra2) - 1),
                  n_era5_below_narr = sum(rmse_era5 < rmse_narr), n_sig_era5_narr = sum(p_era5_narr < 0.05 & dm_era5_narr < 0, na.rm = TRUE),
                  n_sig_narr_era5 = sum(p_era5_narr < 0.05 & dm_era5_narr > 0, na.rm = TRUE),
                  n_era5_below_merra2 = sum(rmse_era5 < rmse_merra2), n_sig_era5_merra2 = sum(p_era5_merra2 < 0.05 & dm_era5_merra2 < 0, na.rm = TRUE),
                  n_narr_below_merra2 = sum(rmse_narr < rmse_merra2), n_sig_narr_merra2 = sum(p_narr_merra2 < 0.05 & dm_narr_merra2 < 0, na.rm = TRUE),
                  n_sig_merra2_narr = sum(p_narr_merra2 < 0.05 & dm_narr_merra2 > 0, na.rm = TRUE)),
              by = .(region, evaluation)]
share <- hours_out[, .(share_hours_imputed_any = mean(share_hours_imputed_any), max_share_hours_imputed_any = max(share_hours_imputed_any),
                       mean_imputed_demand_share = mean(mean_imputed_demand_share)), by = region]
summ <- merge(summ, share, by = "region")
fwrite(summ, file.path(TABLE_DIR, "common_mask_summary.csv"))

cat("\nShare of sample hours with at least one imputed constituent, by region:\n")
print(hours_out[, .(bas = .N, min = min(share_hours_imputed_any), mean = mean(share_hours_imputed_any), max = max(share_hours_imputed_any),
                    mean_imputed_demand_share = mean(mean_imputed_demand_share)), by = region])
cat("\nSummary (regional mean of fold-averaged RMSE; counts of BAs; DM significance at 5%):\n")
print(summ[, .(region, evaluation, hours = round(hours_mean), pct_E_vs_N = round(pct_era5_vs_narr_regmean, 1),
               E_below_N = n_era5_below_narr, sig_E = n_sig_era5_narr, sig_N = n_sig_narr_era5,
               pct_E_vs_M = round(pct_era5_vs_merra2_regmean, 1), E_below_M = n_era5_below_merra2, sig_EM = n_sig_era5_merra2,
               pct_N_vs_M = round(pct_narr_vs_merra2_regmean, 1), N_below_M = n_narr_below_merra2, sig_NM = n_sig_narr_merra2, sig_MN = n_sig_merra2_narr)])
cat("\nCommon-mask check complete. Results saved to output/tables/\n")
