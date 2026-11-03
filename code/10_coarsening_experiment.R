# 10_coarsening_experiment.R
# ERA5-Land coarsening experiment: regrid from 0.1° to 0.3° (~NARR resolution)
# Output-grid sensitivity: tests whether the spatial detail of the ERA5-Land
# temperature field contributes to its advantage. All arms use the same population
# surface (summed to ~0.27° and interpolated onto each grid), so only the
# temperature grid varies.
#
# Pipeline:
#   1. Read coarsened ERA5-Land monthly NetCDF files (0.3° resolution)
#   2. Compute population weights at coarsened grid
#   3. Compute CDH/HDH at cell level, then population-weighted average per BA
#   4. Compute climate norms (3-year cell-level average, matching original pipeline)
#   5. Merge with demand data from existing DW files
#   6. Run demand models and compare: native ERA5-Land vs coarsened vs NARR
#
# Prerequisites:
#   - Run code/preprocessing/6_era5land_python/download_era5land.py (monthly NC files, 2016-2018)
#   - Run code/preprocessing/6_era5land_python/coarsen_era5land.py 3 (coarsens to 0.3°)
#   - Run 01_load_data.R and 01b_align_samples.R
#   - Run 10c_native_control.R (its native-resolution results are read below)
#
# Paths (all defined in 00_setup.R; see data/README.md):
#   coarsened ERA5-Land NetCDFs: COARSEN3X_DIR (env CH3_COARSEN3X_DIR)
#   BA polygons / population grid / demand: SHAPE_FILES, POP_FILE, DATA_PATHS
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

cat("=== ERA5-Land Coarsening Experiment ===\n")
cat("Testing whether ERA5-Land's output-grid detail contributes to its advantage over NARR\n\n")

# --- Configuration ---
# This script runs the 3x level (0.3°, ~NARR); 10b runs 5x (0.5°, ~MERRA2)
COARSEN_DIR   <- COARSEN3X_DIR   # from 00_setup.R; POP_FILE, SHAPE_FILES and DATA_PATHS likewise

nc_files <- sort(list.files(COARSEN_DIR, pattern = "\\.nc$", full.names = TRUE))
if (length(nc_files) == 0) stop("No NetCDF files found in ", COARSEN_DIR)
cat(sprintf("Found %d coarsened monthly NetCDF files\n", length(nc_files)))

# ============================================================
# STEP 1: Read BA shapefiles using sf
# ============================================================
cat("\n--- Step 1: Loading shapefiles ---\n")

sf_e15 <- st_read(SHAPE_FILES[["east"]], quiet = TRUE)
sf_w15 <- st_read(SHAPE_FILES[["west"]], quiet = TRUE)
sf_er  <- st_read(SHAPE_FILES[["ercot"]], quiet = TRUE)

# Convert to terra SpatVector for extract()
vect_e15 <- vect(sf_e15)
vect_w15 <- vect(sf_w15)
vect_er  <- vect(sf_er)

cat("  Loaded East (15), West (15), ERCOT shapefiles\n")

# ============================================================
# STEP 2: Read coarsened ERA5-Land — use ncdf4 directly for
#         reliable time parsing, terra for spatial extraction
# ============================================================
cat("\n--- Step 2: Reading coarsened ERA5-Land data ---\n")

# Read one file to inspect
nc_test <- nc_open(nc_files[1])
lat <- ncvar_get(nc_test, "latitude")
lon <- ncvar_get(nc_test, "longitude")
cat(sprintf("  Coarsened grid: %d lon x %d lat, res ≈ %.2f° x %.2f°\n",
            length(lon), length(lat), abs(mean(diff(lon))), abs(mean(diff(lat)))))
nc_close(nc_test)

# Read first raster to get grid template for cell numbering
r_template <- rast(nc_files[1])
cat(sprintf("  Terra raster: %d layers in first file\n", nlyr(r_template)))

# ============================================================
# STEP 3: Compute population weights at coarsened resolution
# ============================================================
cat("\n--- Step 3: Computing population weights at coarsened grid ---\n")

pop_raw <- rast(POP_FILE)
pop_agg <- aggregate(pop_raw, fact = 32, fun = "sum", na.rm = TRUE)
# Project population to match coarsened temperature grid
pop <- project(pop_agg, r_template[[1]], method = "bilinear")

# Function: extract population-weighted cells for one BA polygon set
calc_pop_weights <- function(ba_vect, pop_rast, sf_label) {
  # extract with weights (fraction of cell covered by polygon)
  ex <- extract(pop_rast, ba_vect, cells = TRUE, weights = TRUE, exact = TRUE)
  setDT(ex)
  setnames(ex, names(ex), c("poly_id", "pop", "cell", "weight"))
  ex <- ex[!is.na(pop) & pop > 0]

  # Map poly_id to BA ID from the vector attribute table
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

cat(sprintf("  Population weights computed: %d unique cells across all BAs\n", length(pop.cells)))

# ============================================================
# STEP 4: Extract temperature at populated cells, compute CDH/HDH
# ============================================================
cat("\n--- Step 4: Extracting temperature and computing CDH/HDH ---\n")

temp.dt.list <- list()
for (i in seq_along(nc_files)) {
  fname <- basename(nc_files[i])
  cat(sprintf("    %s (%d/%d)\n", fname, i, length(nc_files)))

  # Read times from NetCDF
  nc <- nc_open(nc_files[i])
  time_var <- ncvar_get(nc, "valid_time")
  time_units <- ncatt_get(nc, "valid_time", "units")$value
  if (grepl("seconds since", time_units)) {
    origin_str <- sub("seconds since ", "", time_units)
    origin <- as.POSIXct(origin_str, tz = "UTC")
    times <- origin + time_var
  } else if (grepl("hours since", time_units)) {
    origin_str <- sub("hours since ", "", time_units)
    origin <- as.POSIXct(origin_str, tz = "UTC")
    times <- origin + time_var * 3600
  }
  nc_close(nc)

  # Read raster and extract at cell locations
  r <- rast(nc_files[i])
  # Extract values: returns matrix [cells x layers]
  vals <- terra::extract(r, pop.cells)  # pop.cells are cell numbers
  # extract() with cell numbers: first col is ID, rest are layers
  if ("ID" %in% names(vals)) vals$ID <- NULL
  vals_mat <- as.matrix(vals)

  # Build data.table: one row per cell x time
  n_cells <- length(pop.cells)
  n_times <- ncol(vals_mat)

  dt <- data.table(
    cell = rep(as.integer(pop.cells), n_times),
    date_time = rep(times[1:n_times], each = n_cells),
    value = as.vector(vals_mat)
  )
  dt <- dt[!is.na(value)]
  temp.dt.list[[i]] <- dt
}

temp.dt <- rbindlist(temp.dt.list)
rm(temp.dt.list)
gc()
setkey(temp.dt, cell, date_time)

cat(sprintf("  Total cell-hour observations: %s\n", format(nrow(temp.dt), big.mark = ",")))

# Compute CDH and HDH at cell level
cat("  Computing CDH/HDH at cell level...\n")
temp.dt[, value := value - 273.15]  # K to °C
temp.dt[, cdh_18 := pmax(value - 18, 0)]
temp.dt[, hdh_18 := pmax(18 - value, 0)]

# ============================================================
# STEP 5: Compute climate norms (3-year average per cell)
# ============================================================
cat("\n--- Step 5: Computing climate norms (3-year cell average) ---\n")

clima_avg <- temp.dt[, .(climH = mean(hdh_18), climC = mean(cdh_18)), by = cell]
setkey(clima_avg, cell)
cat(sprintf("  Climate norms computed for %d cells\n", nrow(clima_avg)))

# Merge climate norms and compute interaction terms
temp.dt <- temp.dt[clima_avg, on = "cell"]
temp.dt[, climH_H := climH * hdh_18]
temp.dt[, climC_C := climC * cdh_18]

# ============================================================
# STEP 6: Population-weighted aggregation to BA level
# ============================================================
cat("\n--- Step 6: Population-weighted aggregation to BA level ---\n")

# Split population weights by BA
pop.dt.split <- split(pop.dt, by = c("sf", "ID"), drop = TRUE)
invisible(lapply(pop.dt.split, function(dt) setkey(dt, cell)))
setkey(temp.dt, cell)

# Compute BA-level pop-weighted weather
calc.wdh.by.ID.clim <- function(ba.pop.dt, full.temp.dt) {
  ba.temp <- full.temp.dt[ba.pop.dt, nomatch = 0]
  setkey(ba.temp, date_time)
  # Weights rescaled over the cells with data (ERA5-Land has no value over open water)
  wdh <- ba.temp[, .(
    temp   = sum(value * w) / sum(w),
    hdh_18 = sum(hdh_18 * w) / sum(w),
    cdh_18 = sum(cdh_18 * w) / sum(w),
    climH  = sum(climH_H * w) / sum(w),
    climC  = sum(climC_C * w) / sum(w)
  ), by = .(sf, ID, date_time)]
  setkey(wdh, date_time)
  return(wdh)
}

cat("  Aggregating weather to BA level...\n")
wdh.dt <- lapply(pop.dt.split, calc.wdh.by.ID.clim, full.temp.dt = temp.dt)
wdh.dt <- rbindlist(wdh.dt)
wdh.dt[, ID := as.integer(ID)]
setkey(wdh.dt, sf, ID, date_time)

cat(sprintf("  BA-level weather: %s rows\n", format(nrow(wdh.dt), big.mark = ",")))

# Free memory
rm(temp.dt, pop.dt.split)
gc()

# ============================================================
# STEP 7: Merge with demand data and save DW files
# ============================================================
cat("\n--- Step 7: Merging with demand data ---\n")

demand_e15 <- readRDS(DATA_PATHS$demand_east)
demand_w15 <- readRDS(DATA_PATHS$demand_west)
demand_w15 <- set_local_time(as.data.table(demand_w15), 1, "America/Denver")   # El Paso: Mountain time, as in 01_load_data.R

# Function to build DW file (matches original 3_regression.R)
build_DW <- function(demand_dt, wdh_dt, sf_label) {
  wdh_sub <- wdh_dt[sf == sf_label]

  DW <- merge(demand_dt, wdh_sub,
              by.x = c("date_time", "sf_id"),
              by.y = c("date_time", "ID"),
              all.x = FALSE)

  DW <- DW[year > 2015 & year < 2019]  # 2016-2018 only
  DW[, trend1 := 1:.N, by = "sf_id"]
  DW[, yhour := (yday - 1) * 24 + hour]
  DW[, datentz := format(as.POSIXct(strptime(date_time_ntz, "%Y-%m-%d %H:%M:%S", tz = "")),
                         format = "%Y-%m-%d")]
  DW[is.na(datentz), datentz := format(as.POSIXct(strptime(date_time_ntz, "%Y-%m-%d", tz = "")),
                                       format = "%Y-%m-%d")]

  # Select and order columns to match existing DW files
  cols_keep <- c("sf_id", "date_time", "demand", "date_time_ntz", "year", "month", "day",
                 "yday", "hour", "weekdaynum", "trend", "temp", "hdh_18", "cdh_18",
                 "climH", "climC", "datentz", "trend1", "yhour")
  cols_avail <- intersect(cols_keep, names(DW))
  DW <- DW[complete.cases(DW[, ..cols_avail])]
  DW <- DW[, ..cols_avail]

  return(DW)
}

# Build DW files for East, West, ERCOT
cat("  Building East IC DW file...\n")
DWe15_coarse <- build_DW(demand_e15, wdh.dt, "e.15")
cat(sprintf("    East: %d rows, %d BAs\n", nrow(DWe15_coarse), length(unique(DWe15_coarse$sf_id))))

cat("  Building West IC DW file...\n")
DWw15_coarse <- build_DW(demand_w15, wdh.dt, "w.15")
cat(sprintf("    West: %d rows, %d BAs\n", nrow(DWw15_coarse), length(unique(DWw15_coarse$sf_id))))

# ERCOT: demand is embedded in the existing DW file
cat("  Building ERCOT DW file...\n")
DWer_existing <- readRDS(DATA_PATHS$ercot_era5)
ercot_demand <- DWer_existing[, .(sf_id, date_time, demand, tzname, date_time_ntz,
                                   weekday, year, month, day, yday, hour, weekdaynum, trend)]
wdh_ercot <- wdh.dt[sf == "m.t"]
# ERCOT shapefile uses its own ID (e.g., 5723); remap to sf_id=1
ercot_ba_id <- unique(wdh_ercot$ID)
cat(sprintf("    ERCOT BA ID from shapefile: %s\n", paste(ercot_ba_id, collapse = ", ")))
wdh_ercot[, ID := 1L]  # remap to match sf_id=1 in demand data
DWer_coarse <- merge(ercot_demand, wdh_ercot,
                     by.x = c("date_time", "sf_id"),
                     by.y = c("date_time", "ID"),
                     all.x = FALSE)
DWer_coarse <- DWer_coarse[year > 2015 & year < 2019]
if (nrow(DWer_coarse) > 0) {
  DWer_coarse[, trend1 := 1:.N, by = "sf_id"]
  DWer_coarse[, yhour := (yday - 1) * 24 + hour]
  DWer_coarse[, datentz := format(as.POSIXct(strptime(date_time_ntz, "%Y-%m-%d %H:%M:%S", tz = "")),
                                  format = "%Y-%m-%d")]
  DWer_coarse <- DWer_coarse[complete.cases(DWer_coarse[, .(demand, temp, hdh_18, cdh_18)])]
}
cat(sprintf("    ERCOT: %d rows\n", nrow(DWer_coarse)))

# Save
saveRDS(DWe15_coarse, file.path(OUT_DIR, "DWe15_era5_coarse.RDS"))
saveRDS(DWw15_coarse, file.path(OUT_DIR, "DWw15_era5_coarse.RDS"))
saveRDS(DWer_coarse, file.path(OUT_DIR, "DWercot_era5_coarse.RDS"))
cat("  Saved coarsened DW files to output/\n")

# ============================================================
# STEP 8: Run demand models and compare
# ============================================================
cat("\n--- Step 8: Running demand model comparison ---\n")

# Load aligned data for NARR (comparison baseline)
ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))

# Load terra-pipeline native ERA5-Land from 10c (same pipeline as coarsened arms)
cat("  Loading terra-pipeline native ERA5-Land from 10c...\n")
DWe15_native <- readRDS(file.path(OUT_DIR, "DWe15_era5_native_control.RDS"))
DWw15_native <- readRDS(file.path(OUT_DIR, "DWw15_era5_native_control.RDS"))
DWer_native  <- readRDS(file.path(OUT_DIR, "DWercot_era5_native_control.RDS"))

# Align all arms to same hours as aligned data
align_to_existing <- function(coarse_dt, aligned_dt) {
  result <- list()
  for (i in unique(aligned_dt$sf_id)) {
    aligned_hours <- aligned_dt[sf_id == i, date_time]
    result[[i]] <- coarse_dt[sf_id == i & date_time %in% aligned_hours]
  }
  rbindlist(result)
}

cat("  Aligning all arms to matched samples...\n")
DWe15_coarse_aligned <- align_to_existing(DWe15_coarse, ALL_DATA$east$era5)
DWw15_coarse_aligned <- align_to_existing(DWw15_coarse, ALL_DATA$west$era5)
DWe15_native_aligned <- align_to_existing(DWe15_native, ALL_DATA$east$era5)
DWw15_native_aligned <- align_to_existing(DWw15_native, ALL_DATA$west$era5)

# Function to compute leave-one-year-out CV R² for one BA
# Uses fold-averaged metric (average of per-year R² and RMSE) to match
# the cv_r2_one_ba() function in functions.R used by the main analysis
cv_r2_ba <- function(dt, formula, years = 2016:2018) {
  n_folds <- length(years)
  r2_folds <- numeric(n_folds)
  rmse_folds <- numeric(n_folds)
  valid <- 0
  for (k in seq_along(years)) {
    train <- dt[year != years[k], ]
    test  <- dt[year == years[k], ]
    if (nrow(train) == 0 || nrow(test) == 0) next
    valid <- valid + 1
    fit <- lm(formula, data = train)
    actual <- log(test$demand)
    pred <- predict(fit, test)
    residuals <- actual - pred
    ss_res <- sum(residuals^2)
    ss_tot <- sum((actual - mean(actual))^2)
    r2_folds[valid] <- 1 - ss_res / ss_tot
    rmse_folds[valid] <- sqrt(mean(residuals^2))
  }
  if (valid == 0) return(list(R2 = NA, RMSE = NA))
  return(list(R2 = mean(r2_folds[1:valid]), RMSE = mean(rmse_folds[1:valid])))
}

# Run comparison for all BAs
results <- data.frame()

for (reg in c("east", "west")) {
  if (reg == "east") {
    coarse_data <- DWe15_coarse_aligned
    native_data <- DWe15_native_aligned
  } else {
    coarse_data <- DWw15_coarse_aligned
    native_data <- DWw15_native_aligned
  }

  for (i in 1:N_BA) {
    cat(sprintf("  %s BA%d: ", reg, i))

    # Native ERA5-Land (terra pipeline, same as coarsened arms)
    ba_era5 <- native_data[sf_id == i, ]
    r_era5 <- cv_r2_ba(ba_era5, WEATHER_FORMULA)

    # NARR
    ba_narr <- ALL_DATA[[reg]][["narr"]][sf_id == i, ]
    r_narr <- cv_r2_ba(ba_narr, WEATHER_FORMULA)

    # Coarsened ERA5-Land
    ba_coarse <- coarse_data[sf_id == i, ]
    r_coarse <- cv_r2_ba(ba_coarse, WEATHER_FORMULA)

    cat(sprintf("ERA5=%.4f, Coarse=%.4f, NARR=%.4f\n",
                r_era5$R2, r_coarse$R2, r_narr$R2))

    results <- rbind(results, data.frame(
      region = reg, BA = i,
      R2_era5_native = r_era5$R2,
      R2_era5_coarse = r_coarse$R2,
      R2_narr = r_narr$R2,
      RMSE_era5_native = r_era5$RMSE,
      RMSE_era5_coarse = r_coarse$RMSE,
      RMSE_narr = r_narr$RMSE,
      stringsAsFactors = FALSE
    ))
  }
}

# ERCOT
cat("  ERCOT: ")
ba_narr_er <- ALL_DATA$ercot$narr
if (!"sf_id" %in% names(ba_narr_er)) ba_narr_er[, sf_id := 1]
# Native ERA5-Land ERCOT from terra pipeline
ba_era5_er <- DWer_native
if (!"sf_id" %in% names(ba_era5_er)) ba_era5_er[, sf_id := 1]
aligned_hours_er <- ALL_DATA$ercot$era5[, date_time]
if (!"sf_id" %in% names(ALL_DATA$ercot$era5)) ALL_DATA$ercot$era5[, sf_id := 1]
ba_era5_er <- ba_era5_er[date_time %in% aligned_hours_er]

r_era5_er <- cv_r2_ba(ba_era5_er[sf_id == 1], WEATHER_FORMULA)
r_narr_er <- cv_r2_ba(ba_narr_er[sf_id == 1], WEATHER_FORMULA)

# Align ERCOT coarsened
if (nrow(DWer_coarse) > 0) {
  if (!"sf_id" %in% names(DWer_coarse)) DWer_coarse[, sf_id := 1]
  DWer_coarse_aligned <- DWer_coarse[date_time %in% aligned_hours_er]
  r_coarse_er <- cv_r2_ba(DWer_coarse_aligned, WEATHER_FORMULA)
} else {
  r_coarse_er <- list(R2 = NA, RMSE = NA)
}
cat(sprintf("ERA5=%.4f, Coarse=%.4f, NARR=%.4f\n",
            r_era5_er$R2, r_coarse_er$R2, r_narr_er$R2))

results <- rbind(results, data.frame(
  region = "ercot", BA = 1,
  R2_era5_native = r_era5_er$R2,
  R2_era5_coarse = r_coarse_er$R2,
  R2_narr = r_narr_er$R2,
  RMSE_era5_native = r_era5_er$RMSE,
  RMSE_era5_coarse = r_coarse_er$RMSE,
  RMSE_narr = r_narr_er$RMSE,
  stringsAsFactors = FALSE
))

# ============================================================
# STEP 9: Summary and interpretation
# ============================================================
cat("\n=== COARSENING EXPERIMENT RESULTS ===\n\n")

# Key question: Does coarsened ERA5-Land perform like NARR or like native ERA5-Land?
results$diff_native_narr <- results$R2_era5_native - results$R2_narr
results$diff_coarse_narr <- results$R2_era5_coarse - results$R2_narr
results$diff_native_coarse <- results$R2_era5_native - results$R2_era5_coarse

# If resolution explains the difference:
#   coarsened ERA5 ≈ NARR → diff_coarse_narr ≈ 0
# If resolution does NOT explain:
#   coarsened ERA5 ≈ native ERA5 → diff_native_coarse ≈ 0

cat("Average R² across BAs:\n")
for (reg in c("east", "west", "ercot")) {
  r <- results[results$region == reg, ]
  cat(sprintf("  %s: ERA5=%.4f, Coarsened=%.4f, NARR=%.4f\n",
              toupper(reg),
              mean(r$R2_era5_native, na.rm = TRUE),
              mean(r$R2_era5_coarse, na.rm = TRUE),
              mean(r$R2_narr, na.rm = TRUE)))
}

cat("\nCoarsening effect (native minus coarsened R²):\n")
for (reg in c("east", "west")) {
  r <- results[results$region == reg, ]
  cat(sprintf("  %s: ERA5-NARR gap=%.5f, native-coarse diff=%.5f\n",
              toupper(reg), mean(r$diff_native_narr, na.rm = TRUE),
              mean(r$diff_native_coarse, na.rm = TRUE)))
}

# Save results
saveRDS(results, file.path(OUT_DIR, "coarsening_results.RDS"))
fwrite(results, file.path(TABLE_DIR, "coarsening_experiment.csv"))
cat(sprintf("\nResults saved to %s\n", file.path(TABLE_DIR, "coarsening_experiment.csv")))

cat("\nCoarsening experiment complete.\n")
