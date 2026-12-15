# 11d_response_specification.R
# Does the temperature-response specification drive the product ranking or the warming contrasts?
#
# The Weather Model enters temperature only through contemporaneous cooling and heating degree
# hours with a hinge at 18 degC. This script refits it with deliberately limited alternatives,
# on the same matched hours, regions, calendar controls and leave-one-year-out splits, for all
# three products:
#   baseline   cdh_18 + hdh_18 (the main specification)
#   lag        + the mean cooling and heating degree hours of the preceding 24 hours
#              (thermal persistence); hours without a complete 24-hour history are dropped
#              from every specification, so that all are evaluated on the same hours
#   hinge17    cdh_17 + hdh_17 (hinge at 17 degC)
#   hinge16    cdh_16 + hdh_16 (hinge at 16 degC)
#   two_hinge  cdh_18 + hdh_16 + the exposure between 16 and 18 degC (cdh_16 - cdh_18): a
#              piecewise-linear response with knots at 16 and 18 degC
# All degree hours are computed at the grid-cell level before population weighting; they come
# from the intermediate of script 11, which holds thresholds 18, 17 and 16 degC for every BA-hour
# and product (its unperturbed values reproduce the aligned inputs within the gate of script 11).
#
# For each specification and product: out-of-sample RMSE (leave-one-year-out, fold average, as in
# 03), Diebold-Mariano tests of ERA5-Land against NARR and MERRA2 on weekly means (as in 04), and
# the summer response to warming with the coefficients of the full-sample fit, computed as in
# script 11 by shifting every temperature term, lagged terms included. A +1 degC shift of a
# hinge-17 model needs the 16 degC degree hours and a +2 degC shift the 15 degC ones; the
# intermediate stops at 16 degC, so the responses are reported where the thresholds allow:
# +1 and +2 degC for baseline and lag, +1 degC for hinge17, none for hinge16 and two_hinge (all in
# the CSV; the table's second panel shows the baseline and lag specifications only, so that it has
# no empty cells, and the text quotes the hinge17 response).
# For the baseline and lag specifications, the hourly warming factors of the full-sample fits are
# also put on the observed demand as in script 11b (coincident peak window, annual maximum and
# summer energy, BAs added at the same UTC hour), on the hours of this script, so that the
# gigawatt contrast of Section 4.3 can be compared across the two specifications.
#
# Prerequisites: 01b and 11 (reads the perturbation intermediate from output/intermediate/ or the
# archived copy in data/perturbation/, and tables/cv_results_all.csv for a check; 11b's
# tables/perturbation_coincident.csv, if present, for a second check).
# Outputs: tables/response_specification.csv, tables/response_specification_by_ba.csv,
#          tables/response_specification_fit_vs_contrast.csv (by BA: lag-specification RMSE
#          reductions and the change in the ERA5-Land minus NARR summer contrast),
#          tables/response_specification_gw.csv (gigawatt and terawatt-hour increases by
#          specification, product and year), tables/table_response_specification.tex.
# Runtime: about 10 minutes on 4 cores.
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
options(width = 200)
N_CORES  <- max(1, min(4, detectCores() - 2))
REGIONS  <- c("east", "west", "ercot")
PRODUCTS <- c("era5", "narr", "merra2")
LABEL    <- c(era5 = "ERA5-Land", narr = "NARR", merra2 = "MERRA2")
SF_MAP   <- c(east = "e.15", west = "w.15", ercot = "m.t")

ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))
INT_FILE <- perturbation_intermediate()
cat(sprintf("Perturbation intermediate: %s\n", INT_FILE))
recon <- readRDS(INT_FILE)
main_cv <- fread(file.path(TABLE_DIR, "cv_results_all.csv"))

CAL <- "trend1 + ns(hour, df = HOUR_DF) * ns(yhour, df = YHOUR_DF) * factor(weekdaynum)"
SPECS <- list(
  baseline  = list(terms = c("cdh_18", "hdh_18"), label = "Baseline: hinge at 18$^\\circ$C"),
  lag       = list(terms = c("cdh_18", "hdh_18", "lag_cdh_18", "lag_hdh_18"), label = "Preceding 24 h added"),
  hinge17   = list(terms = c("cdh_17", "hdh_17"), label = "Hinge at 17$^\\circ$C"),
  hinge16   = list(terms = c("cdh_16", "hdh_16"), label = "Hinge at 16$^\\circ$C"),
  two_hinge = list(terms = c("cdh_18", "hdh_16", "band_16_18"), label = "Knots at 16 and 18$^\\circ$C"))
formula_of <- function(terms) as.formula(paste("log(demand) ~", CAL, "+", paste(terms, collapse = " + ")))

# Degree-hour changes of every term under a warming of k degC, where the thresholds allow
# (a term at threshold th becomes the term at threshold th - k)
shift_terms <- function(spec, k) {
  terms <- SPECS[[spec]]$terms
  th <- function(t) as.integer(sub(".*_", "", t))
  sapply(terms, function(t) {
    if (t == "band_16_18") return(NA_character_)            # cdh_(16-k) - cdh_(18-k): needs threshold 15 or lower
    base <- sub("_[0-9]+$", "", t); new <- th(t) - k
    if (new < 16) NA_character_ else paste0(base, "_", new)
  })
}

# One BA x product: the hourly design with all terms, and the leave-one-year-out + full-sample fits
unit_results <- function(reg, p, sid) {
  d <- ALL_DATA[[reg]][[p]][sf_id == sid]
  r <- recon[dataset == p & sf == SF_MAP[[reg]] & ID == sid]
  setorder(r, date_time)
  # lagged exposure from the complete hourly reconstruction: mean of the preceding 24 hours
  for (v in c("cdh_18", "hdh_18", "cdh_17", "hdh_17", "cdh_16", "hdh_16"))
    r[, paste0("lag_", v) := shift(frollmean(get(v), 24, align = "right"), 1)]
  r[, `:=`(band_16_18 = cdh_16 - cdh_18, lag_band_16_18 = lag_cdh_16 - lag_cdh_18)]
  m <- merge(d[, .(date_time, demand, year, month, yday, hour, yhour, weekdaynum, trend1)], r, by = "date_time")
  stopifnot(nrow(m) == nrow(d))
  m <- m[!is.na(lag_cdh_18)]   # same hours for every specification
  setorder(m, date_time)
  m[, week := year * 100 + (yday - 1) %/% 7]
  summer <- m$month %in% 6:8
  rbindlist(lapply(names(SPECS), function(spec) {
    f <- formula_of(SPECS[[spec]]$terms)
    # leave-one-year-out residuals
    res <- rbindlist(lapply(YEARS, function(yr) {
      fit <- lm(f, data = m[year != yr])
      data.table(year = yr, week = m$week[m$year == yr], resid = log(m$demand[m$year == yr]) - predict(fit, m[year == yr]))
    }))
    fold_rmse <- res[, .(rmse = sqrt(mean(resid^2))), by = year][, mean(rmse)]
    # warming responses with the full-sample coefficients, and the hourly warming factors
    # exp(warmed prediction - baseline prediction) that script 11b applies to observed demand
    fit <- lm(f, data = m)
    base <- predict(fit, m)
    warmed <- lapply(1:2, function(k) {
      new <- shift_terms(spec, k)
      if (anyNA(new)) return(NULL)
      pert <- copy(m)
      for (t in names(new)) pert[, (t) := get(new[[t]])]   # e.g. cdh_18 -> cdh_17, lag_cdh_18 -> lag_cdh_17
      pp <- predict(fit, pert)
      list(resp = (sum(exp(pp)[summer]) / sum(exp(base)[summer]) - 1) * 100, factor = exp(pp - base))
    })
    resp <- sapply(warmed, function(z) if (is.null(z)) NA_real_ else z$resp)
    hourly <- if (!spec %in% GW_SPECS || is.null(warmed[[1]])) NULL else
      data.table(region = reg, product = p, sf_id = sid, spec = spec, date_time = m$date_time, month = m$month, demand = m$demand,
                 factor_1 = warmed[[1]]$factor, factor_2 = if (is.null(warmed[[2]])) NA_real_ else warmed[[2]]$factor)
    data.table(region = reg, product = p, sf_id = sid, spec = spec, hours = nrow(m), cv_rmse = fold_rmse,
               resp_summer_1 = resp[1], resp_summer_2 = resp[2], resid = list(res), hourly = list(hourly))
  }))
}
GW_SPECS <- c("baseline", "lag")   # specifications whose hourly warming factors are put on observed demand

UNITS <- rbindlist(lapply(REGIONS, function(reg) rbindlist(lapply(PRODUCTS, function(p)
  data.table(region = reg, product = p, sf_id = sort(unique(as.integer(ALL_DATA[[reg]][[p]]$sf_id))))))))
cat(sprintf("Fitting %d specifications x %d units (4 fits each) on %d cores...\n", length(SPECS), nrow(UNITS), N_CORES))
t0 <- Sys.time()
res <- mclapply(seq_len(nrow(UNITS)), function(j) unit_results(UNITS$region[j], UNITS$product[j], UNITS$sf_id[j]), mc.cores = N_CORES)
bad <- vapply(res, function(z) is.null(z) || inherits(z, "try-error"), logical(1))
if (any(bad)) stop("units failed: ", paste(which(bad), collapse = " "))
ba <- rbindlist(res)
cat(sprintf("  done in %.1f min\n", as.numeric(difftime(Sys.time(), t0, units = "mins"))))

# Check: with the baseline terms, NARR and MERRA2 reproduce the fold-averaged RMSE of script 03 up to
# the dropped first day (the reconstruction equals their aligned inputs), ERA5-Land closely
chk <- merge(ba[spec == "baseline", .(region, product, sf_id, cv_rmse)],
             main_cv[, .(region, product = dataset, sf_id = BA, rmse_03 = weather_test_RMSE)], by = c("region", "product", "sf_id"))
cat("Baseline specification vs script 03 (fold-averaged RMSE), max |difference| by product:\n")
print(chk[, .(max_abs_diff = max(abs(cv_rmse - rmse_03)), max_rel_diff_pct = 100 * max(abs(cv_rmse / rmse_03 - 1))), by = product])
stopifnot(chk[, max(abs(cv_rmse / rmse_03 - 1))] < 0.01)

# Diebold-Mariano tests, ERA5-Land vs NARR and vs MERRA2, weekly means, per specification
dm <- rbindlist(lapply(names(SPECS), function(sp) rbindlist(lapply(seq_len(nrow(UNITS[product == "era5"])), function(j) {
  u <- UNITS[product == "era5"][j]
  a <- ba[spec == sp & region == u$region & sf_id == u$sf_id]
  r_e <- a[product == "era5"]$resid[[1]]
  rbindlist(lapply(c("narr", "merra2"), function(p2) {
    r_o <- a[product == p2]$resid[[1]]
    stopifnot(identical(r_e$week, r_o$week))
    t <- dm_test(r_e$resid, r_o$resid, block = r_e$week)
    data.table(spec = sp, region = u$region, sf_id = u$sf_id, pair = paste("era5 vs", p2), dm_stat = t$test_stat, p_value = t$p_value,
               loss_diff = t$mean_loss_diff)
  }))
}))))

# Regional summaries
by_ba <- ba[, .(region, product, sf_id, spec, hours, cv_rmse, resp_summer_1, resp_summer_2)]
fwrite(by_ba, file.path(TABLE_DIR, "response_specification_by_ba.csv"))
w <- dcast(by_ba, spec + region + sf_id ~ product, value.var = c("cv_rmse", "resp_summer_1", "resp_summer_2"))
summ <- w[, .(n_ba = .N,
              rmse_era5 = mean(cv_rmse_era5), rmse_narr = mean(cv_rmse_narr), rmse_merra2 = mean(cv_rmse_merra2),
              rmse_era5_vs_narr_pct = 100 * (mean(cv_rmse_era5) / mean(cv_rmse_narr) - 1),
              rmse_era5_vs_merra2_pct = 100 * (mean(cv_rmse_era5) / mean(cv_rmse_merra2) - 1),
              era5_lower_than_narr = sum(cv_rmse_era5 < cv_rmse_narr), era5_lower_than_merra2 = sum(cv_rmse_era5 < cv_rmse_merra2),
              resp1_era5 = mean(resp_summer_1_era5), resp1_narr = mean(resp_summer_1_narr), resp1_merra2 = mean(resp_summer_1_merra2),
              resp1_era5_minus_narr = mean(resp_summer_1_era5 - resp_summer_1_narr),
              resp2_era5 = mean(resp_summer_2_era5), resp2_narr = mean(resp_summer_2_narr), resp2_merra2 = mean(resp_summer_2_merra2),
              resp2_era5_minus_narr = mean(resp_summer_2_era5 - resp_summer_2_narr)),
          by = .(spec, region)]
dm_summ <- dm[, .(sig_era5 = sum(loss_diff < 0 & p_value < 0.05), sig_other = sum(loss_diff > 0 & p_value < 0.05)), by = .(spec, region, pair)]
summ <- merge(summ, dcast(dm_summ, spec + region ~ pair, value.var = c("sig_era5", "sig_other")), by = c("spec", "region"))
summ[, spec := factor(spec, levels = names(SPECS))]
summ[, region := factor(region, levels = REGIONS)]
setorder(summ, spec, region)
fwrite(summ, file.path(TABLE_DIR, "response_specification.csv"))

# Fit gain versus the change in the ERA5-Land minus NARR contrast, by BA (lag against baseline):
# each product's percentage reduction of out-of-sample RMSE from the baseline, and the change in the
# summer response contrast at +1 degC; the Spearman correlation across BAs is quoted in Section 4.5
wb <- dcast(by_ba[spec %in% c("baseline", "lag")], region + sf_id ~ spec + product, value.var = c("cv_rmse", "resp_summer_1"))
fit_contrast <- wb[, .(region, sf_id,
                       red_era5 = 100 * (1 - cv_rmse_lag_era5 / cv_rmse_baseline_era5),
                       red_narr = 100 * (1 - cv_rmse_lag_narr / cv_rmse_baseline_narr),
                       contrast_baseline = resp_summer_1_baseline_era5 - resp_summer_1_baseline_narr,
                       contrast_lag = resp_summer_1_lag_era5 - resp_summer_1_lag_narr)]
fit_contrast[, `:=`(red_diff = red_era5 - red_narr, contrast_change = contrast_lag - contrast_baseline)]
stopifnot(nrow(fit_contrast) == 31, !anyNA(fit_contrast))
rho_fit_contrast <- cor(fit_contrast$red_diff, fit_contrast$contrast_change, method = "spearman")
fit_contrast[, spearman_red_diff_vs_contrast_change := rho_fit_contrast]
fwrite(fit_contrast, file.path(TABLE_DIR, "response_specification_fit_vs_contrast.csv"))

# ------------------------------------------------------------
# Gigawatts: the hourly warming factors on the observed demand, as in script 11b, for the baseline
# and lag specifications on the hours of this script. Coincident peak window = top 1% of hours of
# the observed regional sum within each year; annual maximum = maximum of the warmed regional
# series minus the observed maximum; summer energy = increase over each BA's local summer hours
# (June-August), summed over the region's BAs. Per year and as the mean of the three years.
# ------------------------------------------------------------
hourly <- rbindlist(ba$hourly)
stopifnot(nrow(hourly) == sum(ba[spec %in% GW_SPECS]$hours), !anyNA(hourly$factor_1), !anyNA(hourly$factor_2))
hourly[, year := as.integer(format(date_time, "%Y", tz = "UTC"))]
# hours covered by every BA of the region (identical across specifications and products)
cov <- hourly[spec == "baseline" & product == "era5", .(n_ba = uniqueN(sf_id)), by = .(region, date_time)]
cov <- merge(cov, hourly[spec == "baseline" & product == "era5", .(n_region = uniqueN(sf_id)), by = region], by = "region")
common <- cov[n_ba == n_region, .(region, date_time)]
regional <- hourly[common, on = c("region", "date_time"), nomatch = 0][
  , .(demand_gw = sum(demand) / 1000, warmed_1 = sum(demand * factor_1) / 1000, warmed_2 = sum(demand * factor_2) / 1000),
  by = .(spec, region, product, year, date_time)]
regional[, peak_window := demand_gw >= quantile(demand_gw, 0.99), by = .(spec, region, product, year)]
long <- melt(regional, id.vars = c("spec", "region", "product", "year", "date_time", "demand_gw", "peak_window"),
             measure.vars = c("warmed_1", "warmed_2"), variable.name = "delta_T", value.name = "warmed_gw")
long[, delta_T := as.integer(sub("warmed_", "", delta_T))]
gw_year <- long[, .(hours = .N, obs_peak_window_gw = mean(demand_gw[peak_window]),
                    add_peak_window_gw = mean(warmed_gw[peak_window] - demand_gw[peak_window]),
                    obs_max_gw = max(demand_gw), add_max_gw = max(warmed_gw) - max(demand_gw)),
                by = .(spec, region, product, delta_T, year)]
summer_e <- melt(hourly[month %in% 6:8, .(`1` = sum(demand * (factor_1 - 1)) / 1e6, `2` = sum(demand * (factor_2 - 1)) / 1e6),
                        by = .(spec, region, product, year)],
                 id.vars = c("spec", "region", "product", "year"), variable.name = "delta_T", value.name = "summer_add_twh")
summer_e[, delta_T := as.integer(as.character(delta_T))]
gw_year <- merge(gw_year, summer_e, by = c("spec", "region", "product", "delta_T", "year"))
gw_mean <- gw_year[, .(year = "mean of years", hours = sum(hours), obs_peak_window_gw = mean(obs_peak_window_gw),
                       add_peak_window_gw = mean(add_peak_window_gw), obs_max_gw = mean(obs_max_gw), add_max_gw = mean(add_max_gw),
                       summer_add_twh = mean(summer_add_twh)), by = .(spec, region, product, delta_T)]
gw_spec <- rbind(gw_year[, year := as.character(year)], gw_mean)
gw_spec[, `:=`(add_peak_window_pct = 100 * add_peak_window_gw / obs_peak_window_gw,
               add_peak_window_minus_narr_gw = add_peak_window_gw - add_peak_window_gw[product == "narr"],
               add_peak_window_minus_merra2_gw = add_peak_window_gw - add_peak_window_gw[product == "merra2"],
               add_max_minus_narr_gw = add_max_gw - add_max_gw[product == "narr"],
               summer_add_minus_narr_twh = summer_add_twh - summer_add_twh[product == "narr"]), by = .(spec, region, delta_T, year)]
gw_spec[, spec := factor(spec, levels = names(SPECS))]
gw_spec[, region := factor(region, levels = REGIONS)]
gw_spec[, product := factor(product, levels = PRODUCTS)]
setorder(gw_spec, spec, delta_T, region, year, product)
fwrite(gw_spec, file.path(TABLE_DIR, "response_specification_gw.csv"))
# Check against script 11b, whose baseline uses all hours and the fits of script 11: the Eastern
# +2 degC peak-window contrast should agree closely (the first day of 2016 is not a peak period)
coinc_file <- file.path(TABLE_DIR, "perturbation_coincident.csv")
if (file.exists(coinc_file)) {
  c11b <- fread(coinc_file)[region == "east" & dataset == "era5" & delta_T == 2 & year == "mean of years"]
  here <- gw_spec[spec == "baseline" & region == "east" & product == "era5" & delta_T == 2 & year == "mean of years"]
  cat(sprintf("Eastern +2 degC peak-window contrast ERA5-Land minus NARR: script 11b %.3f GW, baseline specification here %.3f GW\n",
              c11b$add_peak_window_minus_narr_gw, here$add_peak_window_minus_narr_gw))
  stopifnot(abs(c11b$add_peak_window_minus_narr_gw - here$add_peak_window_minus_narr_gw) < 0.5)
}

# ------------------------------------------------------------
# Table
# ------------------------------------------------------------
num <- function(x, d = 1) ifelse(is.na(x), "n.a.", sub("^-", "$-$", formatC(x, format = "f", digits = d)))
g <- function(spec_, reg, col) summ[spec == spec_ & region == reg][[col]]
# Fit relative to the baseline specification (%): each product's regional-mean RMSE relative to its baseline value, averaged over products
fit_rel <- function(spec_, reg) mean(sapply(c("rmse_era5", "rmse_narr", "rmse_merra2"),
                                            function(col) 100 * (g(spec_, reg, col) / g("baseline", reg, col) - 1)))
tex <- c("\\begin{table}[htbp]", "\\centering",
  paste0("\\caption{Temperature-response specifications: out-of-sample fit and warming responses by product. Every specification keeps ",
         "the calendar controls, the matched hours (hours with a complete 24-hour history), the leave-one-year-out splits and the ",
         "population-weighted degree hours computed at the grid-cell level. ``RMSE vs.\\ baseline'' is a specification's fold-averaged ",
         "out-of-sample log-demand RMSE relative to the baseline's, averaged over the three products (regional means); ``ERA5-Land vs.\\ NARR'' ",
         "is ERA5-Land's RMSE relative to NARR's under that specification, ``Lower'' the number of the 31 BAs in which ERA5-Land's RMSE is ",
         "below NARR's, and ``Signif.'' the BAs in which a Diebold-Mariano test on weekly means favors ERA5-Land / NARR at the 5\\% level. ",
         "The summer responses are equal-BA regional means of the percentage change in predicted summer demand under a $+1^\\circ$C ",
         "perturbation of every temperature term, lagged terms included, and the last column is the ERA5-Land $-$ NARR difference in the ",
         "model-implied increase of coincident Eastern peak-window demand under $+2^\\circ$C, the calculation of Table~\\ref{tab:perturbation_gw} ",
         "on the hours of this table. The second panel compares the baseline with the lagged form only: the archived degree hours ",
         "(thresholds 18, 17 and 16$^\\circ$C) allow the 17$^\\circ$C hinge to be shifted by one degree but not by two, and the 16$^\\circ$C ",
         "hinge and the two-knot form not at all; the 17$^\\circ$C hinge's $+1^\\circ$C response is given in the text.}"),
  "\\label{tab:response_specification}", "\\footnotesize", "\\setlength{\\tabcolsep}{3pt}", "\\begin{tabular}{lrrrrrrcc}", "\\toprule",
  " & \\multicolumn{6}{c}{Out-of-sample RMSE (\\%)} & Lower & Signif. \\\\",
  "\\cmidrule(lr){2-7}",
  " & \\multicolumn{3}{c}{vs.\\ baseline} & \\multicolumn{3}{c}{ERA5-Land vs.\\ NARR} & (of 31) & ERA5-Land \\\\",
  "\\cmidrule(lr){2-4} \\cmidrule(lr){5-7}",
  "Specification & East & West & ERCOT & East & West & ERCOT & & / NARR \\\\", "\\midrule")
for (sp in names(SPECS)) {
  lower <- sum(sapply(REGIONS, function(reg) g(sp, reg, "era5_lower_than_narr")))
  sig_e <- sum(sapply(REGIONS, function(reg) g(sp, reg, "sig_era5_era5 vs narr")))
  sig_n <- sum(sapply(REGIONS, function(reg) g(sp, reg, "sig_other_era5 vs narr")))
  tex <- c(tex, sprintf("%s & %s & %s & %s & %s & %s & %s & %d & %d / %d \\\\", SPECS[[sp]]$label,
                        num(fit_rel(sp, "east")), num(fit_rel(sp, "west")), num(fit_rel(sp, "ercot")),
                        num(g(sp, "east", "rmse_era5_vs_narr_pct")), num(g(sp, "west", "rmse_era5_vs_narr_pct")),
                        num(g(sp, "ercot", "rmse_era5_vs_narr_pct")), lower, sig_e, sig_n))
}
# Second panel as its own tabular, so that its wider headers do not stretch the first panel's columns
gw_east <- function(sp) {   # ERA5-Land minus NARR, coincident Eastern peak window, +2 degC, mean of years (GW)
  v <- gw_spec[spec == sp & region == "east" & product == "era5" & delta_T == 2 & year == "mean of years"]$add_peak_window_minus_narr_gw
  if (length(v) == 1) v else NA_real_
}
tex <- c(tex, "\\bottomrule", "\\end{tabular}", "", "\\vspace{6pt}", "", "\\begin{tabular}{lrrrrrrr}", "\\toprule",
  " & \\multicolumn{3}{c}{Summer response at $+1^\\circ$C, East (\\%)} & \\multicolumn{4}{c}{ERA5-Land $-$ NARR} \\\\",
  "\\cmidrule(lr){2-4} \\cmidrule(lr){5-8}",
  " & & & & \\multicolumn{3}{c}{Summer, $+1^\\circ$C (pp)} & Peak window \\\\",
  "\\cmidrule(lr){5-7}",
  "Specification & ERA5-Land & NARR & MERRA2 & East & West & ERCOT & East, $+2^\\circ$C (GW) \\\\", "\\midrule")
for (sp in GW_SPECS) {   # the forms that can be warmed by one and two degrees and have the gigawatt column; no n.a. cells
  tex <- c(tex, sprintf("%s & %s & %s & %s & %s & %s & %s & %s \\\\", SPECS[[sp]]$label,
                        num(g(sp, "east", "resp1_era5"), 2), num(g(sp, "east", "resp1_narr"), 2), num(g(sp, "east", "resp1_merra2"), 2),
                        num(g(sp, "east", "resp1_era5_minus_narr"), 2), num(g(sp, "west", "resp1_era5_minus_narr"), 2),
                        num(g(sp, "ercot", "resp1_era5_minus_narr"), 2), num(gw_east(sp), 1)))
}
tex <- c(tex, "\\bottomrule", "\\end{tabular}", "\\end{table}")
writeLines(tex, file.path(TABLE_DIR, "table_response_specification.tex"))

# ------------------------------------------------------------
# Console summary
# ------------------------------------------------------------
cat("\n--- Out-of-sample RMSE by specification (regional means; ERA5-Land relative to NARR and MERRA2, %) ---\n")
print(summ[, .(spec, region, rmse_era5 = round(rmse_era5, 4), rmse_narr = round(rmse_narr, 4), rmse_merra2 = round(rmse_merra2, 4),
               vs_narr = round(rmse_era5_vs_narr_pct, 1), vs_merra2 = round(rmse_era5_vs_merra2_pct, 1),
               lower_narr = era5_lower_than_narr, lower_merra2 = era5_lower_than_merra2,
               sig_vs_narr = paste(`sig_era5_era5 vs narr`, `sig_other_era5 vs narr`, sep = "/"),
               sig_vs_merra2 = paste(`sig_era5_era5 vs merra2`, `sig_other_era5 vs merra2`, sep = "/"))], nrows = 100)
cat("\n--- Summer responses (equal-BA regional means, %) at +1 and +2 degC ---\n")
print(summ[, .(spec, region, r1_era5 = round(resp1_era5, 2), r1_narr = round(resp1_narr, 2), r1_merra2 = round(resp1_merra2, 2),
               d1 = round(resp1_era5_minus_narr, 2), r2_era5 = round(resp2_era5, 2), r2_narr = round(resp2_narr, 2),
               r2_merra2 = round(resp2_merra2, 2), d2 = round(resp2_era5_minus_narr, 2))], nrows = 100)
cat(sprintf("\nSpearman correlation across %d BAs between the ERA5-Land minus NARR difference in RMSE reductions (lag vs baseline, %% of baseline) and the change in their summer response contrast: %.3f\n",
            nrow(fit_contrast), rho_fit_contrast))
cat("\n--- Gigawatts on observed demand (coincident, mean of years): peak window, annual maximum, summer energy ---\n")
print(gw_spec[year == "mean of years", .(spec, delta_T, region, product, obs_peak_window_gw = round(obs_peak_window_gw, 1),
               add_peak_window_gw = round(add_peak_window_gw, 2), pct = round(add_peak_window_pct, 2),
               minus_narr_gw = round(add_peak_window_minus_narr_gw, 2), minus_merra2_gw = round(add_peak_window_minus_merra2_gw, 2),
               add_max_gw = round(add_max_gw, 2), max_minus_narr_gw = round(add_max_minus_narr_gw, 2),
               summer_add_twh = round(summer_add_twh, 2), summer_minus_narr_twh = round(summer_add_minus_narr_twh, 2))], nrows = 100)
cat("\nSpecification check complete. Saved response_specification.csv, response_specification_by_ba.csv, response_specification_fit_vs_contrast.csv, response_specification_gw.csv and table_response_specification.tex\n")
