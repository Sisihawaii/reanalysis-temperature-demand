# 10c_native_control.R
# Process native 0.1° ERA5-Land through the SAME terra pipeline used for
# coarsened data. Memory-efficient: processes month-by-month.
#
# Two passes:
#   Pass 1: Compute cell-level climate norms (mean CDH/HDH over 3 years)
#   Pass 2: Compute BA-level pop-weighted weather using climate norms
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

library(terra)
library(sf)
library(ncdf4)

cat("=== Native (0.1°) ERA5-Land Control — same terra pipeline ===\n\n")

# --- Configuration ---
NATIVE_DIR  <- ERA5LAND_DIR   # from 00_setup.R; POP_FILE, SHAPE_FILES and DATA_PATHS likewise

nc_files <- sort(list.files(NATIVE_DIR, pattern = "^era5land_t2m_.*\\.nc$", full.names = TRUE))
cat(sprintf("Found %d monthly NetCDF files\n", length(nc_files)))

# --- Step 1: Load BA shapefiles ---
cat("\n--- Step 1: Loading shapefiles ---\n")
sf_e15 <- st_read(SHAPE_FILES[["east"]], quiet = TRUE)
sf_w15 <- st_read(SHAPE_FILES[["west"]], quiet = TRUE)
sf_er  <- st_read(SHAPE_FILES[["ercot"]], quiet = TRUE)
vect_e15 <- vect(sf_e15); vect_w15 <- vect(sf_w15); vect_er <- vect(sf_er)

# --- Step 2: Population weights ---
cat("\n--- Step 2: Computing population weights ---\n")
r_template <- rast(nc_files[1])
nc_test <- nc_open(nc_files[1])
cat(sprintf("  Grid: %d lon x %d lat\n", length(ncvar_get(nc_test, "longitude")),
            length(ncvar_get(nc_test, "latitude"))))
nc_close(nc_test)

pop_raw <- rast(POP_FILE)
pop_agg <- aggregate(pop_raw, fact = 32, fun = "sum", na.rm = TRUE)  # fact=32 matches coarsening scripts and original pipeline
pop <- project(pop_agg, r_template[[1]], method = "bilinear")

calc_pop_weights <- function(ba_vect, pop_rast, sf_label) {
  ex <- extract(pop_rast, ba_vect, cells = TRUE, weights = TRUE, exact = TRUE)
  setDT(ex)
  setnames(ex, names(ex), c("poly_id", "pop", "cell", "weight"))
  ex <- ex[!is.na(pop) & pop > 0]
  ba_ids <- as.data.frame(ba_vect)$ID
  ex[, ID := ba_ids[poly_id]]
  ex[, w.pop := pop * weight]
  ex[, w := w.pop / sum(w.pop), by = ID]
  ex[, sf := sf_label]
  ex[, .(sf, ID, cell, w)]
}

pop_e15 <- calc_pop_weights(vect_e15, pop, "e.15")
pop_w15 <- calc_pop_weights(vect_w15, pop, "w.15")
pop_er  <- calc_pop_weights(vect_er, pop, "m.t")
pop.dt <- rbindlist(list(pop_e15, pop_w15, pop_er))
setkey(pop.dt, sf, ID, cell)
pop.cells <- pop.dt[, unique(cell)]
cat(sprintf("  Population weights: %d unique cells\n", length(pop.cells)))

rm(pop_raw, pop_agg, pop, r_template); gc()

# Helper: read one month's data at populated cells
read_month <- function(nc_path) {
  nc <- nc_open(nc_path)
  time_var <- ncvar_get(nc, "valid_time")
  time_units <- ncatt_get(nc, "valid_time", "units")$value
  if (grepl("seconds since", time_units)) {
    origin <- as.POSIXct(sub("seconds since ", "", time_units), tz = "UTC")
    times <- origin + time_var
  } else {
    origin <- as.POSIXct(sub("hours since ", "", time_units), tz = "UTC")
    times <- origin + time_var * 3600
  }
  nc_close(nc)

  r <- rast(nc_path)
  vals <- terra::extract(r, pop.cells)
  if ("ID" %in% names(vals)) vals$ID <- NULL
  vals_mat <- as.matrix(vals)

  n_cells <- length(pop.cells)
  n_times <- ncol(vals_mat)
  dt <- data.table(
    cell = rep(as.integer(pop.cells), n_times),
    date_time = rep(times[1:n_times], each = n_cells),
    value = as.vector(vals_mat)
  )
  dt <- dt[!is.na(value)]
  dt[, value := value - 273.15]
  dt[, cdh_18 := pmax(value - 18, 0)]
  dt[, hdh_18 := pmax(18 - value, 0)]
  return(dt)
}

# --- Pass 1: Compute climate norms (cell-level 3-year means) ---
cat("\n--- Pass 1: Computing climate norms ---\n")
# Accumulate running sums for cell-level means
clima_sum <- data.table(cell = as.integer(pop.cells), sum_hdh = 0.0, sum_cdh = 0.0, n = 0L)
setkey(clima_sum, cell)

for (i in seq_along(nc_files)) {
  fname <- basename(nc_files[i])
  cat(sprintf("    %s (%d/%d)\n", fname, i, length(nc_files)))
  dt <- read_month(nc_files[i])
  cell_stats <- dt[, .(sum_hdh = sum(hdh_18), sum_cdh = sum(cdh_18), n = .N), by = cell]
  clima_sum[cell_stats, on = "cell", `:=`(
    sum_hdh = sum_hdh + i.sum_hdh,
    sum_cdh = sum_cdh + i.sum_cdh,
    n = n + i.n
  )]
  rm(dt, cell_stats); gc()
}

clima_sum[, climH := sum_hdh / n]
clima_sum[, climC := sum_cdh / n]
clima_norms <- clima_sum[, .(cell, climH, climC)]
setkey(clima_norms, cell)
cat(sprintf("  Climate norms for %d cells\n", nrow(clima_norms)))

rm(clima_sum); gc()

# --- Pass 2: Month-by-month BA-level aggregation ---
cat("\n--- Pass 2: BA-level aggregation (month by month) ---\n")

pop.dt.split <- split(pop.dt, by = c("sf", "ID"), drop = TRUE)
invisible(lapply(pop.dt.split, function(dt) setkey(dt, cell)))

calc.wdh.by.ID.clim <- function(ba.pop.dt, month.temp.dt) {
  ba.temp <- month.temp.dt[ba.pop.dt, nomatch = 0]
  if (nrow(ba.temp) == 0) return(NULL)
  setkey(ba.temp, date_time)
  # Weights rescaled over the cells with data (ERA5-Land has no value over open water)
  wdh <- ba.temp[, .(
    temp   = sum(value * w) / sum(w),
    hdh_18 = sum(hdh_18 * w) / sum(w),
    cdh_18 = sum(cdh_18 * w) / sum(w),
    climH  = sum(climH_H * w) / sum(w),
    climC  = sum(climC_C * w) / sum(w)
  ), by = .(sf, ID, date_time)]
  return(wdh)
}

wdh_all <- list()
for (i in seq_along(nc_files)) {
  fname <- basename(nc_files[i])
  cat(sprintf("    %s (%d/%d)\n", fname, i, length(nc_files)))
  dt <- read_month(nc_files[i])
  # Add climate norms and interaction terms
  dt <- dt[clima_norms, on = "cell", nomatch = 0]
  dt[, climH_H := climH * hdh_18]
  dt[, climC_C := climC * cdh_18]
  setkey(dt, cell)

  month_wdh <- lapply(pop.dt.split, calc.wdh.by.ID.clim, month.temp.dt = dt)
  month_wdh <- rbindlist(month_wdh[!sapply(month_wdh, is.null)])
  wdh_all[[i]] <- month_wdh
  rm(dt, month_wdh); gc()
}

wdh.dt <- rbindlist(wdh_all)
rm(wdh_all); gc()
wdh.dt[, ID := as.integer(ID)]
setkey(wdh.dt, sf, ID, date_time)
cat(sprintf("  Total BA-level rows: %s\n", format(nrow(wdh.dt), big.mark = ",")))

# --- Step 3: Merge with demand and save ---
cat("\n--- Step 3: Merging with demand ---\n")
demand_e15 <- readRDS(DATA_PATHS$demand_east)
demand_w15 <- readRDS(DATA_PATHS$demand_west)
demand_w15 <- set_local_time(as.data.table(demand_w15), 1, "America/Denver")   # El Paso: Mountain time, as in 01_load_data.R

build_DW <- function(demand_dt, wdh_dt, sf_label) {
  wdh_sub <- wdh_dt[sf == sf_label]
  DW <- merge(demand_dt, wdh_sub,
              by.x = c("date_time", "sf_id"), by.y = c("date_time", "ID"), all.x = FALSE)
  DW <- DW[year > 2015 & year < 2019]
  DW[, trend1 := 1:.N, by = "sf_id"]
  DW[, yhour := (yday - 1) * 24 + hour]
  DW[, datentz := format(as.POSIXct(strptime(date_time_ntz, "%Y-%m-%d %H:%M:%S", tz="")), format="%Y-%m-%d")]
  DW[is.na(datentz), datentz := format(as.POSIXct(strptime(date_time_ntz, "%Y-%m-%d", tz="")), format="%Y-%m-%d")]
  cols <- c("sf_id","date_time","demand","date_time_ntz","year","month","day","yday","hour",
            "weekdaynum","trend","temp","hdh_18","cdh_18","climH","climC","datentz","trend1","yhour")
  cols_avail <- intersect(cols, names(DW))
  DW <- DW[complete.cases(DW[, ..cols_avail]), ..cols_avail]
  return(DW)
}

DWe15_native <- build_DW(demand_e15, wdh.dt, "e.15")
DWw15_native <- build_DW(demand_w15, wdh.dt, "w.15")
cat(sprintf("  East: %d rows, West: %d rows\n", nrow(DWe15_native), nrow(DWw15_native)))

# ERCOT
DWer_existing <- readRDS(DATA_PATHS$ercot_era5)
ercot_demand <- DWer_existing[, .(sf_id, date_time, demand, tzname, date_time_ntz,
                                   weekday, year, month, day, yday, hour, weekdaynum, trend)]
wdh_ercot <- wdh.dt[sf == "m.t"]
wdh_ercot[, ID := 1L]
DWer_native <- merge(ercot_demand, wdh_ercot,
                     by.x = c("date_time", "sf_id"), by.y = c("date_time", "ID"), all.x = FALSE)
DWer_native <- DWer_native[year > 2015 & year < 2019]
if (nrow(DWer_native) > 0) {
  DWer_native[, trend1 := 1:.N, by = "sf_id"]
  DWer_native[, yhour := (yday - 1) * 24 + hour]
  DWer_native[, datentz := format(as.POSIXct(strptime(date_time_ntz, "%Y-%m-%d %H:%M:%S", tz="")), format="%Y-%m-%d")]
  DWer_native <- DWer_native[complete.cases(DWer_native[, .(demand, temp, hdh_18, cdh_18)])]
}
cat(sprintf("  ERCOT: %d rows\n", nrow(DWer_native)))

saveRDS(DWe15_native, file.path(OUT_DIR, "DWe15_era5_native_control.RDS"))
saveRDS(DWw15_native, file.path(OUT_DIR, "DWw15_era5_native_control.RDS"))
saveRDS(DWer_native, file.path(OUT_DIR, "DWercot_era5_native_control.RDS"))

# --- Step 4: Compare with original pipeline ---
cat("\n--- Step 4: Comparing native control vs original pipeline ---\n")
ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))

cv_r2_ba <- function(dt, formula, years = 2016:2018) {
  n_folds <- length(years)
  r2_folds <- rmse_folds <- numeric(n_folds)
  valid <- 0
  for (k in seq_along(years)) {
    train <- dt[year != years[k]]; test <- dt[year == years[k]]
    if (nrow(train)==0 || nrow(test)==0) next
    valid <- valid + 1
    fit <- lm(formula, data=train)
    actual <- log(test$demand); pred <- predict(fit, test)
    residuals <- actual - pred
    ss_res <- sum(residuals^2); ss_tot <- sum((actual - mean(actual))^2)
    r2_folds[valid] <- 1 - ss_res/ss_tot
    rmse_folds[valid] <- sqrt(mean(residuals^2))
  }
  if (valid==0) return(list(R2=NA, RMSE=NA))
  list(R2 = mean(r2_folds[1:valid]), RMSE = mean(rmse_folds[1:valid]))
}

align_to <- function(new_dt, ref_dt) {
  result <- list()
  for (i in unique(ref_dt$sf_id)) {
    hrs <- ref_dt[sf_id == i, date_time]
    result[[i]] <- new_dt[sf_id == i & date_time %in% hrs]
  }
  rbindlist(result)
}

DWe15_nat_a <- align_to(DWe15_native, ALL_DATA$east$era5)
DWw15_nat_a <- align_to(DWw15_native, ALL_DATA$west$era5)

results <- data.frame()
for (reg in c("east", "west")) {
  ref_data <- ALL_DATA[[reg]][["era5"]]
  nat_data <- if (reg == "east") DWe15_nat_a else DWw15_nat_a
  for (i in 1:N_BA) {
    r_old <- cv_r2_ba(ref_data[sf_id == i], WEATHER_FORMULA)
    r_new <- cv_r2_ba(nat_data[sf_id == i], WEATHER_FORMULA)
    cat(sprintf("  %s BA%d: old=%.4f, terra=%.4f, diff=%+.5f\n",
                reg, i, r_old$R2, r_new$R2, r_new$R2 - r_old$R2))
    results <- rbind(results, data.frame(
      region=reg, BA=i,
      R2_old_pipeline=r_old$R2, R2_terra_pipeline=r_new$R2,
      RMSE_old=r_old$RMSE, RMSE_terra=r_new$RMSE, stringsAsFactors=FALSE))
  }
}

# ERCOT
ba_era5_er <- ALL_DATA$ercot$era5
if (!"sf_id" %in% names(ba_era5_er)) ba_era5_er[, sf_id := 1]
DWer_nat_a <- DWer_native[date_time %in% ba_era5_er[sf_id==1, date_time]]
if (!"sf_id" %in% names(DWer_nat_a)) DWer_nat_a[, sf_id := 1]
r_old_er <- cv_r2_ba(ba_era5_er[sf_id==1], WEATHER_FORMULA)
r_new_er <- cv_r2_ba(DWer_nat_a[sf_id==1], WEATHER_FORMULA)
cat(sprintf("  ercot: old=%.4f, terra=%.4f, diff=%+.5f\n",
            r_old_er$R2, r_new_er$R2, r_new_er$R2 - r_old_er$R2))
results <- rbind(results, data.frame(region="ercot", BA=1,
    R2_old_pipeline=r_old_er$R2, R2_terra_pipeline=r_new_er$R2,
    RMSE_old=r_old_er$RMSE, RMSE_terra=r_new_er$RMSE, stringsAsFactors=FALSE))

write.csv(results, file.path(TABLE_DIR, "native_control_comparison.csv"), row.names=FALSE)
saveRDS(results, file.path(OUT_DIR, "native_control_results.RDS"))

cat("\n=== Pipeline Comparison Summary ===\n")
for (reg in c("east", "west", "ercot")) {
  d <- results[results$region == reg, ]
  diff <- d$R2_terra_pipeline - d$R2_old_pipeline
  cat(sprintf("  %s: mean diff=%+.5f, range=[%+.5f, %+.5f]\n",
      toupper(reg), mean(diff), min(diff), max(diff)))
}
cat("\nNative control complete.\n")
