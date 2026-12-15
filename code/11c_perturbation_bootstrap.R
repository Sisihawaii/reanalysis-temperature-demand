# 11c_perturbation_bootstrap.R
# Block-bootstrap intervals for the model-implied warming responses and, above all, for the
# differences between products.
#
# The three products' responses in script 11 are point estimates from models fitted on the same
# three years. This script refits every BA x product Weather Model on resampled calendar blocks
# and recomputes the +1 / +2 degC responses, so that the paired differences between products
# (ERA5-Land minus NARR, and so on) get intervals that reflect estimation uncertainty.
#
# Resampling: within each of the three years the local calendar is cut into blocks of L weeks
# (days 1-7L, 7L+1-14L, ... of the year). A draw assigns to every block position b and every
# year slot s a source year y*(s, b), drawn with replacement from 2016-2018, and takes the rows
# of block b of year y*(s, b) in place of block b of year s. Every calendar block is therefore
# present three times in every draw, which preserves the seasonal coverage and the calendar
# covariates, and the same assignment is used for all 31 BAs and all three products, which
# preserves the dependence across BAs and products that makes the paired differences
# informative. L = 1 is the main setting; L = 2 and 4 show the sensitivity to longer blocks,
# since the loss differentials of 04_diebold_mariano.R are autocorrelated over about a week.
# The draws are generated once in the parent process from a fixed seed, so the results do not
# depend on the number of cores.
#
# Each refit uses the model matrix of the full sample (the spline bases keep their knots), fitted
# on the resampled rows and evaluated on all hours of the sample, as script 11 evaluates its
# leave-one-year-out refits. Responses are the ratios of script 11: summed exponentiated
# predictions over the window with and without the perturbation. The coincident peak-window
# contrast of 11b is recomputed as well: the change in the observed regional sum over the
# observed peak window (top 1% of hours of each year, averaged over years), in GW. With the
# full sample in place of a draw, the script reproduces the responses of script 11 and the
# peak-window changes of 11b, and stops otherwise.
#
# Inference is conditional on the three study years: the draws reuse their weather and demand,
# and cannot stand in for additional independent years.
#
# Prerequisites: 01b, 11 and 11b. Reads the perturbation intermediate (output/intermediate/ or
# the archived copy in data/perturbation/), tables/perturbation_sensitivity.csv and
# tables/perturbation_coincident.csv.
# Outputs: tables/perturbation_bootstrap.csv, tables/table_perturbation_bootstrap.tex;
#          the draws go to output/intermediate/perturbation_bootstrap_draws.RDS (not tracked).
# Runtime: about two hours on 8 cores for 300 draws with weekly blocks and 150 draws at each of
# the two longer block lengths (CH3_BOOT_DRAWS overrides the number of weekly draws; the longer
# block lengths get half as many). With CH3_BOOT_SUMMARY_ONLY=1 the script skips the refits and
# rebuilds the summaries and the table from the saved draws (seconds).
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

N_DRAWS      <- as.integer(Sys.getenv("CH3_BOOT_DRAWS", unset = "300"))
SUMMARY_ONLY <- Sys.getenv("CH3_BOOT_SUMMARY_ONLY", unset = "") != ""
DRAWS_FILE   <- file.path(OUT_DIR, "intermediate", "perturbation_bootstrap_draws.RDS")
BLOCK_WEEKS <- c(1, 2, 4)
DRAWS_BY_L  <- c("1" = N_DRAWS, "2" = N_DRAWS %/% 2L, "4" = N_DRAWS %/% 2L)
SEED        <- 20261118
N_CORES     <- max(1, detectCores() - 2)
REGIONS     <- c("east", "west", "ercot")
PRODUCTS    <- c("era5", "narr", "merra2")
LABEL       <- c(era5 = "ERA5-Land", narr = "NARR", merra2 = "MERRA2")
SF_MAP      <- c(east = "e.15", west = "w.15", ercot = "m.t")
PAIRS       <- list(c("era5", "narr"), c("era5", "merra2"), c("narr", "merra2"))

ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))
INT_FILE <- perturbation_intermediate()
cat(sprintf("Perturbation intermediate: %s\n", INT_FILE))
recon <- readRDS(INT_FILE)
sens  <- fread(file.path(TABLE_DIR, "perturbation_sensitivity.csv"))
coinc <- fread(file.path(TABLE_DIR, "perturbation_coincident.csv"))
UNITS <- rbindlist(lapply(REGIONS, function(reg) rbindlist(lapply(PRODUCTS, function(p)
  data.table(region = reg, product = p, sf_id = sort(unique(as.integer(ALL_DATA[[reg]][[p]]$sf_id))))))))
stopifnot(nrow(UNITS) == 93)

# Hours covered by every BA of a region, and the observed peak window of each year (as in 11b)
reg_hours <- lapply(setNames(REGIONS, REGIONS), function(reg) {
  d <- ALL_DATA[[reg]]$era5[, .(sf_id, date_time, demand)]
  h <- d[, .(n = .N, demand_gw = sum(demand) / 1000), by = date_time][n == uniqueN(d$sf_id)]
  h[, year := as.integer(format(date_time, "%Y", tz = "UTC"))]
  h[, peak_window := demand_gw >= quantile(demand_gw, 0.99), by = year]
  setkey(h, date_time)
  h[]
})

# Draws: source years by slot and block position, generated once from the seed
set.seed(SEED)
ASSIGN <- lapply(setNames(BLOCK_WEEKS, BLOCK_WEEKS), function(L) {
  nb <- ceiling(366 / (7 * L))
  lapply(seq_len(DRAWS_BY_L[[as.character(L)]]), function(i) matrix(sample.int(3, 3 * nb, replace = TRUE), nrow = 3))
})

# ------------------------------------------------------------
# One BA x product unit: build its design once, then run every draw
# ------------------------------------------------------------
unit_draws <- function(reg, p, sid) {
  d <- ALL_DATA[[reg]][[p]][sf_id == sid]
  r <- recon[dataset == p & sf == SF_MAP[[reg]] & ID == sid,
             .(date_time, rcdh_18 = cdh_18, rhdh_18 = hdh_18, rcdh_17 = cdh_17, rhdh_17 = hdh_17, rcdh_16 = cdh_16, rhdh_16 = hdh_16)]
  m <- merge(d, r, by = "date_time")
  stopifnot(nrow(m) == nrow(d))
  setorder(m, date_time)
  X <- model.matrix(WEATHER_FORMULA, m); y <- log(m$demand)
  wcol <- match(c("cdh_18", "hdh_18"), colnames(X)); stopifnot(!anyNA(wcol))
  deltas <- list(cbind(m$rcdh_17 - m$rcdh_18, m$rhdh_17 - m$rhdh_18), cbind(m$rcdh_16 - m$rcdh_18, m$rhdh_16 - m$rhdh_18))
  summer <- m$month %in% 6:8; peak <- m$demand >= quantile(m$demand, 0.99)
  h <- reg_hours[[reg]]
  hidx <- match(m$date_time, h$date_time); pw <- !is.na(hidx) & h$peak_window[ifelse(is.na(hidx), 1L, hidx)]
  pw_years <- h$year[hidx[pw]]; n_pw <- table(h$year[h$peak_window])   # hours in each year's peak window
  yr <- m$year - 2015L; bday <- m$yday - 1L
  evaluate <- function(idx, L, draw) {
    beta <- .lm.fit(X[idx, , drop = FALSE], y[idx])$coefficients
    base <- as.vector(X %*% beta); e_b <- exp(base)
    rbindlist(lapply(1:2, function(k) {
      shift <- as.vector(deltas[[k]] %*% beta[wcol]); e_p <- exp(base + shift)
      # contribution to the regional peak-window change: mean over each year's peak-window hours of
      # observed demand x (factor - 1), averaged over years (GW)
      contrib <- m$demand[pw] * (exp(shift[pw]) - 1) / 1000
      pw_gw <- mean(tapply(contrib, pw_years, sum) / as.numeric(n_pw[names(tapply(contrib, pw_years, sum))]))
      data.table(region = reg, product = p, sf_id = sid, block_weeks = L, draw = draw, delta_T = k,
                 pct_summer = (sum(e_p[summer]) / sum(e_b[summer]) - 1) * 100,
                 pct_peak = (sum(e_p[peak]) / sum(e_b[peak]) - 1) * 100,
                 base_summer = sum(e_b[summer]), pert_summer = sum(e_p[summer]), pw_gw = pw_gw)
    }))
  }
  out <- list(evaluate(seq_along(y), 0L, 0L))   # block_weeks 0 = the full sample
  for (L in BLOCK_WEEKS) {
    b <- bday %/% (7L * L)
    for (i in seq_len(DRAWS_BY_L[[as.character(L)]])) {
      a <- ASSIGN[[as.character(L)]][[i]]
      idx <- unlist(lapply(1:3, function(s) unlist(lapply(seq_len(ncol(a)), function(bb) which(yr == a[s, bb] & b == bb - 1L)))))
      out[[length(out) + 1]] <- evaluate(idx, L, i)
    }
  }
  rbindlist(out)
}

if (SUMMARY_ONLY) {
  if (!file.exists(DRAWS_FILE)) stop("CH3_BOOT_SUMMARY_ONLY is set but ", DRAWS_FILE, " does not exist: run the script once without it")
  ba <- readRDS(DRAWS_FILE)
  N_DRAWS <- ba[block_weeks == 1, max(draw)]
  cat(sprintf("Summary-only mode: %d units x (%s draws + 1) read from %s\n", uniqueN(ba[, .(region, product, sf_id)]),
              paste(ba[block_weeks > 0, max(draw), by = block_weeks][order(block_weeks), V1], collapse = " + "), DRAWS_FILE))
} else {
  cat(sprintf("Fitting %d units x (%s draws + 1) on %d cores...\n", nrow(UNITS), paste(DRAWS_BY_L, collapse = " + "), N_CORES))
  t0 <- Sys.time()
  res <- mclapply(seq_len(nrow(UNITS)), function(j) unit_draws(UNITS$region[j], UNITS$product[j], UNITS$sf_id[j]), mc.cores = N_CORES)
  bad <- vapply(res, function(z) is.null(z) || inherits(z, "try-error"), logical(1))
  if (any(bad)) stop("units failed: ", paste(which(bad), collapse = " "))
  ba <- rbindlist(res)
  cat(sprintf("  done in %.1f min\n", as.numeric(difftime(Sys.time(), t0, units = "mins"))))
  saveRDS(ba, DRAWS_FILE)
}

# ------------------------------------------------------------
# Reproduction check: the full sample gives the responses of script 11 and the peak-window changes of 11b
# ------------------------------------------------------------
full <- ba[block_weeks == 0]
chk <- merge(full, sens[, .(region, product = dataset, sf_id = BA, delta_T, s11_summer = pct_summer, s11_peak = pct_peak)],
             by = c("region", "product", "sf_id", "delta_T"))
stopifnot(nrow(chk) == 186, max(abs(chk$pct_summer - chk$s11_summer)) < 1e-8, max(abs(chk$pct_peak - chk$s11_peak)) < 1e-8)
pw_full <- full[, .(pw_gw = sum(pw_gw)), by = .(region, product, delta_T)]
pw_chk <- merge(pw_full, coinc[year == "mean of years", .(region, product = dataset, delta_T, pw_11b = add_peak_window_gw)],
                by = c("region", "product", "delta_T"))
stopifnot(nrow(pw_chk) == 18, max(abs(pw_chk$pw_gw - pw_chk$pw_11b)) < 1e-8)
cat("Reproduction check passed: BA responses of script 11 and peak-window changes of 11b (to 1e-8)\n")

# ------------------------------------------------------------
# Regional quantities per draw, paired differences, percentile intervals
# ------------------------------------------------------------
regional <- ba[, .(summer_mean = mean(pct_summer), peak_mean = mean(pct_peak),
                   summer_total = (sum(pert_summer) / sum(base_summer) - 1) * 100, coincident_peak_window_gw = sum(pw_gw)),
               by = .(block_weeks, draw, region, product, delta_T)]
QUANT <- c("summer_mean", "summer_total", "peak_mean", "coincident_peak_window_gw")
long <- melt(regional, id.vars = c("block_weeks", "draw", "region", "product", "delta_T"), measure.vars = QUANT,
             variable.name = "quantity", value.name = "value")
wide <- dcast(long, block_weeks + draw + region + delta_T + quantity ~ product, value.var = "value")
for (pr in PAIRS) wide[, paste(pr, collapse = "_minus_") := get(pr[1]) - get(pr[2])]
SERIES <- c(PRODUCTS, sapply(PAIRS, paste, collapse = "_minus_"))
point <- wide[block_weeks == 0]
summ <- rbindlist(lapply(SERIES, function(v)
  wide[block_weeks > 0, .(series = v, estimate = point[.BY, on = .(region, delta_T, quantity)][[v]],
                          ci_lo = quantile(get(v), 0.025), ci_hi = quantile(get(v), 0.975), boot_sd = sd(get(v)),
                          share_positive = mean(get(v) > 0), n_draws = .N),
       by = .(block_weeks, region, delta_T, quantity)]))
summ[, region := factor(region, levels = REGIONS)]
setorder(summ, block_weeks, quantity, delta_T, region)
fwrite(summ, file.path(TABLE_DIR, "perturbation_bootstrap.csv"))

# ------------------------------------------------------------
# Table: summer responses and paired differences with 95% intervals (weekly blocks)
# ------------------------------------------------------------
fmt <- function(x, d = 2) {
  s <- formatC(x, format = "f", digits = d)
  sub("^-", "$-$", s)   # math minus for negative values
}
cell <- function(r, d = 2) sprintf("%s [%s, %s]", fmt(r$estimate, d), fmt(r$ci_lo, d), fmt(r$ci_hi, d))
row3 <- function(lab, r) sprintf("%s & %s & %s & %s \\\\", lab, cell(r[region == "east"]), cell(r[region == "west"]), cell(r[region == "ercot"]))
tex <- c("\\begin{table}[htbp]", "\\centering",
  paste0("\\caption{Model-implied summer demand responses (equal-BA regional means, percent) and their differences between products, ",
         "with 95\\% block-bootstrap intervals in brackets. Every BA $\\times$ product Weather Model is refitted on ", N_DRAWS,
         " draws that resample the three years in blocks of one calendar week, jointly for all BAs and products, and the responses ",
         "are recomputed as in Section~\\ref{sec:perturbation}. The last panel gives the difference between the ERA5-Land- and ",
         "NARR-based models in the change of the observed regional demand over the peak window, in GW (Table~\\ref{tab:perturbation_gw}). ",
         "Inference is conditional on the three study years.}"),
  "\\label{tab:perturbation_bootstrap}", "\\footnotesize", "\\setlength{\\tabcolsep}{4pt}", "\\begin{tabular}{lccc}", "\\toprule",
  " & East & West & ERCOT \\\\", "\\midrule")
for (k in 1:2) {
  tex <- c(tex, sprintf("\\multicolumn{4}{l}{\\textit{Summer response to $+%d^\\circ$C (percent)}} \\\\", k))
  for (v in SERIES) {
    lab <- if (v %in% PRODUCTS) LABEL[[v]] else { pr <- strsplit(v, "_minus_")[[1]]; sprintf("%s $-$ %s", LABEL[[pr[1]]], LABEL[[pr[2]]]) }
    tex <- c(tex, row3(lab, summ[block_weeks == 1 & delta_T == k & quantity == "summer_mean" & series == v]))
  }
  tex <- c(tex, "\\midrule")
}
tex <- c(tex, "\\multicolumn{4}{l}{\\textit{Coincident peak-window response, ERA5-Land $-$ NARR (GW)}} \\\\")
for (k in 1:2) tex <- c(tex, row3(sprintf("$+%d^\\circ$C", k),
                                  summ[block_weeks == 1 & delta_T == k & quantity == "coincident_peak_window_gw" & series == "era5_minus_narr"]))
tex <- c(tex, "\\bottomrule", "\\end{tabular}", "\\end{table}")
writeLines(tex, file.path(TABLE_DIR, "table_perturbation_bootstrap.tex"))

# ------------------------------------------------------------
# Console summary
# ------------------------------------------------------------
cat("\n--- Summer response (equal-BA mean, %), weekly blocks: estimate [95% interval] ---\n")
print(summ[block_weeks == 1 & quantity == "summer_mean", .(delta_T, region, series, estimate = round(estimate, 2),
            ci_lo = round(ci_lo, 2), ci_hi = round(ci_hi, 2), share_positive = round(share_positive, 3))], nrows = 100)
cat("\n--- ERA5-Land minus NARR, summer mean, by block length ---\n")
print(summ[series == "era5_minus_narr" & quantity == "summer_mean", .(block_weeks, delta_T, region, estimate = round(estimate, 2),
            ci_lo = round(ci_lo, 2), ci_hi = round(ci_hi, 2), boot_sd = round(boot_sd, 3), share_positive = round(share_positive, 3))], nrows = 100)
cat("\n--- Coincident peak-window contrast, ERA5-Land minus NARR (GW), by block length ---\n")
print(summ[series == "era5_minus_narr" & quantity == "coincident_peak_window_gw",
           .(block_weeks, delta_T, region, estimate = round(estimate, 2), ci_lo = round(ci_lo, 2), ci_hi = round(ci_hi, 2))], nrows = 100)
cat("\nBootstrap complete. Saved perturbation_bootstrap.csv and table_perturbation_bootstrap.tex\n")
