# 01_load_data.R
# Load all demand-weather datasets, rescale the ERA5-Land population weights to
# sum to one, correct the NARR time stamps and West BA 1's time zone, check that
# the three products are aligned in time, and perform basic validation
# Prerequisites: Run 00_setup.R first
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

cat("Loading all demand-weather datasets...\n")

# --- Load East Interconnect (15 BAs) ---
DWe_era5   <- data.table(readRDS(DATA_PATHS$era5_east))
DWe_narr   <- data.table(readRDS(DATA_PATHS$narr_east))
DWe_merra2 <- data.table(readRDS(DATA_PATHS$merra2_east))

# --- Load West Interconnect (15 BAs) ---
DWw_era5   <- data.table(readRDS(DATA_PATHS$era5_west))
DWw_narr   <- data.table(readRDS(DATA_PATHS$narr_west))
DWw_merra2 <- data.table(readRDS(DATA_PATHS$merra2_west))

# --- Load ERCOT ---
DWer_era5   <- data.table(readRDS(DATA_PATHS$ercot_era5))
DWer_narr   <- data.table(readRDS(DATA_PATHS$ercot_narr))
DWer_merra2 <- data.table(readRDS(DATA_PATHS$ercot_merra2))

# --- ERA5-Land population weights: rescale to sum to one ---
# ERA5-Land is a land-only product. The original preprocessing dropped grid cells
# without an ERA5-Land value (open water) but did not rescale the remaining
# population weights, so each archived ERA5-Land series (temp, CDH, HDH and the
# climate terms) equals m times the population-weighted mean over the cells with
# data, where m, the retained weight mass, is constant within a BA. Because
# cdh_18 - hdh_18 = temp - 18 m in every hour, m is recovered exactly from the
# archived columns; dividing by it restores weights that sum to one. NARR and
# MERRA2 cover every cell (m = 1). Demand-model fits are unchanged by this
# rescaling (the weather terms enter linearly); temperature levels and fitted
# coefficients become comparable across products.
WEIGHTED_COLS <- c("temp", "hdh_18", "cdh_18", "climH", "climC")
RAW <- list(east  = list(era5 = DWe_era5,  narr = DWe_narr,  merra2 = DWe_merra2),
            west  = list(era5 = DWw_era5,  narr = DWw_narr,  merra2 = DWw_merra2),
            ercot = list(era5 = DWer_era5, narr = DWer_narr, merra2 = DWer_merra2))
mass <- rbindlist(lapply(names(RAW), function(reg) rbindlist(lapply(names(RAW[[reg]]), function(ds)
  RAW[[reg]][[ds]][, .(region = reg, dataset = ds,
                       m = mean((temp - cdh_18 + hdh_18) / 18, na.rm = TRUE),
                       m_range = diff(range((temp - cdh_18 + hdh_18) / 18, na.rm = TRUE))),
                   by = sf_id]))))
stopifnot(all(mass$m_range < 1e-9), all(mass$m > 0.9 & mass$m < 1 + 1e-9),
          all(abs(mass[dataset != "era5", m] - 1) < 1e-9))
rm(RAW)

rescale_era5 <- function(dt, reg) {
  dt <- copy(dt)
  dt[mass[region == reg & dataset == "era5"], on = "sf_id", m_w := i.m]
  for (col in intersect(WEIGHTED_COLS, names(dt))) set(dt, j = col, value = dt[[col]] / dt$m_w)
  dt[, m_w := NULL][]
}
DWe_era5  <- rescale_era5(DWe_era5,  "east")
DWw_era5  <- rescale_era5(DWw_era5,  "west")
DWer_era5 <- rescale_era5(DWer_era5, "ercot")
fwrite(mass[dataset == "era5", .(region, BA = as.integer(sf_id), m)],
       file.path(TABLE_DIR, "era5land_weight_mass.csv"))
cat(sprintf("ERA5-Land weights rescaled to sum to one (retained mass m = %.4f-%.4f, mean %.4f; NARR/MERRA2 m = 1)\n",
            min(mass[dataset == "era5", m]), max(mass[dataset == "era5", m]), mean(mass[dataset == "era5", m])))

# --- NARR: undo a one-hour offset in the archived time stamps ---
# NARR's 3-hourly analyses are valid at 00, 03, ..., 21 UTC, but the original NARR
# preprocessing stored them one hour late: the archived hourly series passes exactly through
# the 3-hourly values at 01, 04, ..., 22 UTC, and it ends at 22:00 UTC on 2018-12-31 although
# the last analysis is at 21:00. Each NARR weather value therefore belongs one hour before its
# time stamp. ERA5-Land and MERRA2 are correctly timed (see the timing check below).
# The evidence from the archived files is written to tables/narr_timing_audit.csv;
# code/audit/narr_timing_rawcheck.R cross-checks cell values against a raw NARR file.

# Correlation between a product's hour-to-hour temperature changes and ERA5-Land's at lags
# -2..2 (lag k compares the product at t + k with ERA5-Land at t): one row per BA, one column per lag
lag_corr_ba <- function(ref, dt) {
  m <- merge(ref[, .(sf_id, date_time, t_ref = temp)], dt[, .(sf_id, date_time, t = temp)],
             by = c("sf_id", "date_time"))
  matrix(sapply(-2:2, function(k) m[, {
    a <- diff(t); b <- diff(t_ref); n <- length(a)
    .(r = if (k >= 0) cor(a[(1 + k):n], b[1:(n - k)]) else cor(a[1:(n + k)], b[(1 - k):n]))
  }, by = sf_id]$r), ncol = 5)
}
# Audit rows from that matrix: the mean over BAs at each lag and the number of BAs whose
# correlation is highest at each lag
lag_rows <- function(r, reg, label) data.table(
  region = reg,
  check = c(rep(paste0("lag_corr_with_era5_", label), 5), rep(paste0("bas_with_max_corr_", label), 5)),
  setting = rep(paste0("lag=", -2:2), 2),
  value = c(colMeans(r), tabulate(max.col(r, ties.method = "first"), nbins = 5)))
# Largest error, over BAs, when each BA's hourly series is re-interpolated (cubic spline, as in
# the NARR preprocessing) from the hours of one UTC phase (hour mod 3 = 0, 1, 2): only the phase
# of the series' 3-hourly anchors reproduces it
anchor_phase_error <- function(dt) {
  err <- rbindlist(lapply(sort(unique(dt$sf_id)), function(b) {
    x <- dt[sf_id == b, .(date_time, temp)]
    full <- data.table(date_time = seq(min(x$date_time), max(x$date_time), by = "hour"))
    full[x, on = "date_time", temp := i.temp]
    h <- as.integer(format(full$date_time, "%H", tz = "UTC"))
    data.table(phase = 0:2, e = sapply(0:2, function(k) {
      anchor <- which(h %% 3 == k & !is.na(full$temp))
      inner  <- setdiff(which(!is.na(full$temp)), anchor)
      inner  <- inner[inner > 48 & inner < nrow(full) - 48]
      max(abs(splinefun(anchor, full$temp[anchor], method = "fmm")(inner) - full$temp[inner]))
    }))
  }))
  err[, .(max_error = max(e)), by = phase]$max_error
}
last_utc_hour <- function(dt) as.integer(format(max(dt$date_time), "%H", tz = "UTC"))
utc_offsets <- function(dt) range(((dt$hour - as.integer(format(dt$date_time, "%H", tz = "UTC"))) %% 24) - 24)

NARR_ARCHIVED <- list(east = DWe_narr, west = DWw_narr, ercot = DWer_narr)
ERA5_REF      <- list(east = DWe_era5, west = DWw_era5, ercot = DWer_era5)
timing_audit <- rbindlist(lapply(names(NARR_ARCHIVED), function(reg) rbind(
  data.table(region = reg,
             check = c(rep("anchor_phase_max_error_degC", 3), "last_hour_utc_2018_12_31_narr", "last_hour_utc_2018_12_31_era5"),
             setting = c(paste0("utc_hour_mod3=", 0:2), "archived", "archived"),
             value = c(anchor_phase_error(NARR_ARCHIVED[[reg]]),
                       last_utc_hour(NARR_ARCHIVED[[reg]]), last_utc_hour(ERA5_REF[[reg]]))),
  lag_rows(lag_corr_ba(ERA5_REF[[reg]], NARR_ARCHIVED[[reg]]), reg, "before_shift"))))
rm(NARR_ARCHIVED, ERA5_REF)

shift_narr <- function(dt) {
  w <- dt[, c("sf_id", "date_time", WEIGHTED_COLS), with = FALSE][, date_time := date_time - 3600]
  out <- merge(dt[, !WEIGHTED_COLS, with = FALSE], w, by = c("sf_id", "date_time"))   # drops the last hour
  setcolorder(out, names(dt))[]
}
DWe_narr  <- shift_narr(DWe_narr)
DWw_narr  <- shift_narr(DWw_narr)
DWer_narr <- shift_narr(DWer_narr)
cat("NARR weather values moved one hour earlier (archived time stamps are one hour late)\n")

# --- West BA 1 (El Paso Electric): Mountain, not Central, time ---
# The original preprocessing gave each BA the time zone of its polygon centroid, which for
# El Paso Electric falls in Central time; El Paso and Las Cruces observe Mountain time.
epe_before <- utc_offsets(DWw_era5[sf_id == 1])
DWw_era5   <- set_local_time(DWw_era5,   1, "America/Denver")
DWw_narr   <- set_local_time(DWw_narr,   1, "America/Denver")
DWw_merra2 <- set_local_time(DWw_merra2, 1, "America/Denver")
timing_audit <- rbind(timing_audit, data.table(
  region = "west", check = "west_ba1_utc_offset_hours",
  setting = c("before:standard", "before:daylight", "after:standard", "after:daylight"),
  value = c(epe_before, utc_offsets(DWw_era5[sf_id == 1]))))

# --- Timing check: hourly temperature changes must line up across products ---
# For each region, the correlation between a product's hour-to-hour temperature changes and
# ERA5-Land's, averaged over BAs, must peak at lag 0 (a misdated product peaks at +-1 h).
check_timing <- function(ref, dt, label) {
  r <- lag_corr_ba(ref, dt)
  best <- (-2:2)[which.max(colMeans(r))]
  cat(sprintf("  %-13s mean correlation of hourly changes with ERA5-Land at lags -2..2: %s -> best lag %+d h\n",
              label, paste(sprintf("%.3f", colMeans(r)), collapse = " "), best))
  if (best != 0) stop(sprintf("%s is misaligned in time with ERA5-Land by %+d h", label, best))
  r
}
cat("\n=== Timing check ===\n")
after <- list(
  east  = list(narr = check_timing(DWe_era5,  DWe_narr,  "East NARR"),  merra2 = check_timing(DWe_era5,  DWe_merra2,  "East MERRA2")),
  west  = list(narr = check_timing(DWw_era5,  DWw_narr,  "West NARR"),  merra2 = check_timing(DWw_era5,  DWw_merra2,  "West MERRA2")),
  ercot = list(narr = check_timing(DWer_era5, DWer_narr, "ERCOT NARR"), merra2 = check_timing(DWer_era5, DWer_merra2, "ERCOT MERRA2")))
timing_audit <- rbind(timing_audit, rbindlist(lapply(names(after), function(reg) rbindlist(lapply(names(after[[reg]]), function(ds)
  lag_rows(after[[reg]][[ds]], reg, paste0("after_shift_", ds)))))))
fwrite(timing_audit, file.path(TABLE_DIR, "narr_timing_audit.csv"))
cat("\nNARR timing audit (tables/narr_timing_audit.csv):\n")
print(dcast(timing_audit[check %in% c("anchor_phase_max_error_degC", "lag_corr_with_era5_before_shift", "lag_corr_with_era5_after_shift_narr",
                                      "bas_with_max_corr_before_shift", "bas_with_max_corr_after_shift_narr",
                                      "bas_with_max_corr_after_shift_merra2")],
            region + check ~ setting, value.var = "value"), digits = 3)

# --- Basic data validation ---
cat("\n=== Data Dimensions ===\n")
datasets <- list(
  "East ERA5"   = DWe_era5,   "East NARR"   = DWe_narr,   "East MERRA2" = DWe_merra2,
  "West ERA5"   = DWw_era5,   "West NARR"   = DWw_narr,   "West MERRA2" = DWw_merra2,
  "ERCOT ERA5"  = DWer_era5,  "ERCOT NARR"  = DWer_narr,  "ERCOT MERRA2"= DWer_merra2
)

for (nm in names(datasets)) {
  dt <- datasets[[nm]]
  cat(sprintf("  %-15s: %d rows x %d cols | BAs: %s | Years: %s\n",
              nm, nrow(dt), ncol(dt),
              paste(sort(unique(dt$sf_id)), collapse=","),
              paste(sort(unique(dt$year)), collapse=",")))
}

# Check that key columns exist in all datasets
required_cols <- c("sf_id", "demand", "trend1", "hour", "yhour",
                   "weekdaynum", "year", "month", "cdh_18", "hdh_18")
cat("\n=== Column availability ===\n")
for (nm in names(datasets)) {
  dt <- datasets[[nm]]
  missing <- setdiff(required_cols, names(dt))
  if (length(missing) > 0) {
    cat(sprintf("  %-15s: MISSING columns: %s\n", nm, paste(missing, collapse=", ")))
  } else {
    cat(sprintf("  %-15s: All required columns present\n", nm))
  }
  # Check for climate columns
  has_clim <- all(c("climH", "climC") %in% names(dt))
  cat(sprintf("  %-15s: Climate variables (climH, climC): %s\n", nm, ifelse(has_clim, "YES", "NO")))
}

# Check for NAs in key columns
cat("\n=== Missing values in demand column ===\n")
for (nm in names(datasets)) {
  dt <- datasets[[nm]]
  na_count <- sum(is.na(dt$demand))
  cat(sprintf("  %-15s: %d NAs in demand (%.2f%%)\n",
              nm, na_count, 100 * na_count / nrow(dt)))
}

# Summary of temperature variables across datasets
cat("\n=== Temperature variable summary (CDH_18) ===\n")
for (nm in names(datasets)) {
  dt <- datasets[[nm]]
  cat(sprintf("  %-15s: mean=%.2f  sd=%.2f  max=%.2f\n",
              nm, mean(dt$cdh_18, na.rm=T), sd(dt$cdh_18, na.rm=T), max(dt$cdh_18, na.rm=T)))
}

cat("\n=== Temperature variable summary (HDH_18) ===\n")
for (nm in names(datasets)) {
  dt <- datasets[[nm]]
  cat(sprintf("  %-15s: mean=%.2f  sd=%.2f  max=%.2f\n",
              nm, mean(dt$hdh_18, na.rm=T), sd(dt$hdh_18, na.rm=T), max(dt$hdh_18, na.rm=T)))
}

# Store all datasets in a named list for easy access
ALL_DATA <- list(
  east = list(era5 = DWe_era5, narr = DWe_narr, merra2 = DWe_merra2),
  west = list(era5 = DWw_era5, narr = DWw_narr, merra2 = DWw_merra2),
  ercot = list(era5 = DWer_era5, narr = DWer_narr, merra2 = DWer_merra2)
)

# Save consolidated data list for downstream scripts
saveRDS(ALL_DATA, file.path(OUT_DIR, "all_data.RDS"))

cat("\nData loading complete. ALL_DATA object saved to output/all_data.RDS\n")
cat("Use ALL_DATA$east$era5, ALL_DATA$west$narr, etc. to access datasets.\n")
