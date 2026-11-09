# 3_build_weather.R
# Later-period inputs, step 3: BA-level temperature and degree hours for 2019-2020.
#
# NARR      rebuilt from the raw NOAA PSL files air.2m.YYYY.nc with the cells and population
#           weights of the original preprocessing (data/cells/narr_popweight.RDS): 3-hourly
#           analyses spline-interpolated to hourly per cell (cubic "fmm" spline, as
#           zoo::na.spline in the original), anchored at the analysis times 00, 03, ..., 21 UTC.
# ERA5-Land from monthly NetCDFs (1b_download_era5land.py) with population weights built on the
#           NetCDF grid as in scripts 10c and 11, rescaled over the cells with data.
# MERRA2    from daily subsets of collection M2I1NXASM (1c_download_merra2.py) with the cells
#           and weights of the original preprocessing (data/cells/merra2_popweight.RDS).
#
# Validation on the analysis period: the same code applied to the raw 2015-2018 NARR files, to
# four months of the 2016-2018 ERA5-Land files and to the available MERRA2 validation days must
# reproduce the degree hours of the aligned sample, otherwise the script stops.
#
# Reads output/all_data_aligned.RDS (01b). Writes data/later_period/weather_later_<product>.RDS
# (region, sf_id, date_time in UTC, temp, cdh_18, hdh_18) and
# output/tables/later_weather_rebuild_validation.csv.
# Run by hand (not by run_all.sh):
#   Rscript code/later_period/3_build_weather.R [validate] [narr] [era5] [merra2]
#   (default: validate narr era5)
# ============================================================

# Locate code/ (the parent of this file's folder) whether source()d or run with Rscript
CODE_DIR <- local({
  d <- NULL
  for (fr in rev(sys.frames())) {
    if (exists("ofile", envir = fr, inherits = FALSE)) { d <- dirname(dirname(get("ofile", envir = fr))); break }
  }
  if (is.null(d) && Sys.getenv("CH3_ROOT") != "") d <- file.path(Sys.getenv("CH3_ROOT"), "code")
  if (is.null(d)) {
    f <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE))
    if (length(f)) d <- dirname(dirname(f[1]))
  }
  if (is.null(d)) "code" else d
})
source(file.path(CODE_DIR, "00_setup.R"))
source(file.path(CODE_DIR, "functions.R"))
library(ncdf4)
library(terra)
library(sf)

steps <- commandArgs(TRUE)
if (!length(steps)) steps <- c("validate", "narr", "era5")
stopifnot(steps %in% c("validate", "narr", "era5", "merra2"))

SF_MAP <- c(east = "e.15", west = "w.15", ercot = "m.t")   # region labels of the weight files
narr_file     <- function(y) file.path(LATER_RAW_DIR, "narr", sprintf("air.2m.%d.nc", y))
era5_later    <- function() sort(list.files(file.path(LATER_RAW_DIR, "era5land"), pattern = "^era5land_t2m_.*\\.nc$", full.names = TRUE))
merra2_files  <- function(folder) sort(list.files(file.path(LATER_RAW_DIR, folder), pattern = "\\.nc4$", full.names = TRUE))
later_weather <- function(product) file.path(LATER_DIR, sprintf("weather_later_%s.RDS", product))
dir.create(LATER_DIR, recursive = TRUE, showWarnings = FALSE)

normalize_ercot_id <- function(pop_dt) {   # ERCOT polygon ID 5723 -> sf_id 1, as in script 11
  pop_dt[, ID := as.integer(ID)]
  pop_dt[sf == "m.t", ID := 1L]
  pop_dt
}

# Population-weighted BA series from an hourly cell x time matrix (rows in the order of `cells`)
weight_to_ba <- function(pop, cells, hourly, times, rescale = FALSE) {
  out <- rbindlist(lapply(split(pop, by = c("sf", "ID"), drop = TRUE), function(p) {
    h <- hourly[match(p$cell, cells), , drop = FALSE]
    w <- p$w
    if (rescale) {   # ERA5-Land: water cells are missing in every hour; rescale over the cells with data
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

# ------------------------------------------------------------
# NARR
# ------------------------------------------------------------
# The cell numbers of the original preprocessing index a crop of the NARR grid (154 columns
# starting at x = 125; row 1 at y = 170): x = (cell - 1) mod 154 + 125, y = 170 - (cell - 1) div 154.
# With this mapping the raw 2015-2018 files reproduce the analysis sample (validation below).
build_narr_ba <- function(years) {
  pop <- normalize_ercot_id(as.data.table(readRDS(CELL_FILES$narr_pop))[sf %in% SF_MAP])
  cells <- sort(unique(pop$cell))
  x <- (cells - 1L) %% 154L + 125L; y <- 170L - (cells - 1L) %/% 154L
  x0 <- min(x); nx <- max(x) - x0 + 1L; y0 <- min(y); ny <- max(y) - y0 + 1L
  idx <- (y - y0) * nx + (x - x0) + 1L
  blocks <- lapply(years, function(yr) {
    nc <- nc_open(narr_file(yr)); on.exit(nc_close(nc))
    stopifnot(grepl("^hours since 1800-1-1", ncatt_get(nc, "time", "units")$value))
    t <- as.POSIXct("1800-01-01", tz = "UTC") + ncvar_get(nc, "time") * 3600
    a <- ncvar_get(nc, "air", start = c(x0, y0, 1), count = c(nx, ny, -1))
    list(t = t, v = matrix(a, ncol = length(t))[idx, , drop = FALSE])
  })
  t3 <- do.call(c, lapply(blocks, `[[`, "t"))
  v3 <- do.call(cbind, lapply(blocks, `[[`, "v")) - 273.15
  rm(blocks); invisible(gc())
  stopifnot(all(diff(as.numeric(t3)) == 3 * 3600), !anyNA(v3),      # complete 3-hourly record
            as.integer(format(t3, "%H", tz = "UTC")) %% 3 == 0)     # analyses at 00, 03, ..., 21 UTC
  th <- seq(min(t3), max(t3), by = "hour")
  knots <- match(t3, th); xout <- seq_along(th)
  hourly <- matrix(NA_real_, nrow(v3), length(th))
  for (i in seq_len(nrow(v3))) hourly[i, ] <- spline(knots, v3[i, ], xout = xout, method = "fmm")$y
  rm(v3); invisible(gc())
  weight_to_ba(pop, cells, hourly, th)
}

# ------------------------------------------------------------
# ERA5-Land
# ------------------------------------------------------------
read_nc_times <- function(nc_path) {
  nc <- nc_open(nc_path); on.exit(nc_close(nc))
  u <- ncatt_get(nc, "valid_time", "units")$value
  v <- ncvar_get(nc, "valid_time")
  if (grepl("seconds since", u)) as.POSIXct(sub("seconds since ", "", u), tz = "UTC") + v
  else as.POSIXct(sub("hours since ", "", u), tz = "UTC") + v * 3600
}

# Population weights on the grid of the monthly NetCDFs, built as in scripts 10c and 11: the SEDAC
# counts summed over 32 x 32 blocks, interpolated bilinearly onto the grid, times the share of
# each cell inside the BA. If script 11 has saved its weights, the two must agree.
era5_weights <- function(template_file) {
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
  saved <- file.path(OUT_DIR, "intermediate", "popweight_era5land_nc_template.RDS")
  if (file.exists(saved)) {
    s <- readRDS(saved); setkey(s, sf, ID, cell)
    stopifnot(identical(w[, .(sf, ID, cell)], s[, .(sf, ID, cell)]), max(abs(w$w - s$w)) < 1e-12)
    cat("  ERA5-Land weights equal those saved by script 11\n")
  }
  w
}

build_era5_ba <- function(nc_files, pop) {
  cells <- pop[, sort(unique(cell))]
  template <- rast(nc_files[1])
  out <- rbindlist(lapply(nc_files, function(f) {
    r <- rast(f)
    stopifnot(compareGeom(r, template, lyrs = FALSE, stopOnError = FALSE))   # same grid as the weights
    times <- read_nc_times(f)
    vals <- as.matrix(terra::extract(r, cells)) - 273.15
    stopifnot(ncol(vals) == length(times))
    res <- weight_to_ba(pop, cells, vals, times, rescale = TRUE)
    cat(sprintf("  %s: %d BA-hours\n", basename(f), nrow(res)))
    res
  }))
  setkey(out, region, sf_id, date_time)
  out[]
}

# ------------------------------------------------------------
# MERRA2
# ------------------------------------------------------------
# The cell numbers of the original preprocessing index the 200 x 195 grid of the original
# download (longitudes from 171.875 W in steps of 0.625, latitudes from 90 N downward in steps
# of 0.5): lon = -171.875 + 0.625 * ((cell - 1) mod 200), lat = 90 - 0.5 * ((cell - 1) div 200).
# Cells are matched to the daily files by coordinate, so any subset that covers them works.
build_merra2_ba <- function(nc_files) {
  pop <- normalize_ercot_id(as.data.table(readRDS(CELL_FILES$merra2_pop))[sf %in% SF_MAP])
  cells <- sort(unique(pop$cell))
  cell_lon <- -171.875 + 0.625 * ((cells - 1L) %% 200L); cell_lat <- 90 - 0.5 * ((cells - 1L) %/% 200L)
  daily <- lapply(nc_files, function(f) {
    nc <- nc_open(f); on.exit(nc_close(nc))
    u <- ncatt_get(nc, "time", "units")$value
    stopifnot(grepl("^minutes since ", u))
    t <- as.POSIXct(sub("minutes since ", "", u), tz = "UTC") + ncvar_get(nc, "time") * 60
    ilon <- match(round(cell_lon, 3), round(as.vector(ncvar_get(nc, "lon")), 3))
    ilat <- match(round(cell_lat, 3), round(as.vector(ncvar_get(nc, "lat")), 3))
    stopifnot(!anyNA(ilon), !anyNA(ilat), length(t) == 24)
    a <- ncvar_get(nc, "T2M")   # lon x lat x time
    v <- vapply(seq_along(t), function(k) a[cbind(ilon, ilat, k)], numeric(length(cells))) - 273.15
    list(t = t, v = v)
  })
  th <- do.call(c, lapply(daily, `[[`, "t"))
  stopifnot(!anyDuplicated(th))
  weight_to_ba(pop, cells, do.call(cbind, lapply(daily, `[[`, "v")), th)
}

# ------------------------------------------------------------
# Validation against the aligned analysis sample (2016-2018)
# ------------------------------------------------------------
validate_against_sample <- function(rec, product, label, partial = FALSE) {
  ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))
  rbindlist(lapply(names(SF_MAP), function(reg) {
    orig <- ALL_DATA[[reg]][[product]][, .(sf_id = as.integer(sf_id), date_time, cdh_o = cdh_18, hdh_o = hdh_18, temp_o = temp)]
    m <- merge(orig, rec[region == reg], by = c("sf_id", "date_time"))
    last48 <- m$date_time > max(orig$date_time) - 48 * 3600   # the spline's end condition differs in the last hours
    m[, .(check = label, product = product, region = reg,
          hours_sample = if (partial) NA_integer_ else nrow(orig), hours_matched = .N,
          mean_abs_err_dh = mean(c(abs(cdh_18 - cdh_o), abs(hdh_18 - hdh_o))),
          max_abs_err_dh = max(c(abs(cdh_18 - cdh_o), abs(hdh_18 - hdh_o))),
          max_abs_err_dh_excl_last_48h = max(c(abs(cdh_18 - cdh_o), abs(hdh_18 - hdh_o))[rep(!last48, 2)]),
          max_abs_err_temp = max(abs(temp - temp_o)))]
  }))
}

if ("validate" %in% steps) {
  cat("\n=== Validation: rebuild the analysis period from the raw files ===\n")
  # NARR 2015-2018: the span over which the original preprocessing ran its spline
  v_narr <- validate_against_sample(build_narr_ba(2015:2018), "narr", "NARR rebuilt from raw air.2m.2015-2018.nc")
  print(v_narr)
  # ERA5-Land: four months spread over the analysis period, with weights built on a later-period file
  f_era5 <- file.path(ERA5LAND_DIR, sprintf("era5land_t2m_%s.nc", c("2016_01", "2016_07", "2017_10", "2018_08")))
  stopifnot(compareGeom(rast(f_era5[1]), rast(era5_later()[1]), lyrs = FALSE, stopOnError = FALSE))
  v_era5 <- validate_against_sample(build_era5_ba(f_era5, era5_weights(era5_later()[1])), "era5",
                                    "ERA5-Land rebuilt for 2016-01, 2016-07, 2017-10, 2018-08", partial = TRUE)
  print(v_era5)
  # MERRA2: the days in merra2_validation/ (1c_download_merra2.py validation; a file of the original download)
  f_merra2 <- merra2_files("merra2_validation")
  v_merra2 <- NULL
  if (length(f_merra2)) {
    v_merra2 <- validate_against_sample(build_merra2_ba(f_merra2), "merra2",
                                        sprintf("MERRA2 rebuilt for %d day(s) of 2016-2018", length(f_merra2)), partial = TRUE)
    print(v_merra2)
  }
  val <- rbind(v_narr, v_era5, v_merra2)
  fwrite(val, file.path(TABLE_DIR, "later_weather_rebuild_validation.csv"))
  stopifnot(val[product == "narr", all(hours_matched == hours_sample & max_abs_err_dh_excl_last_48h < 1e-6)],
            val[product == "era5", all(mean_abs_err_dh < 0.01 & max_abs_err_dh < 0.10)],   # tolerances of script 11
            val[product == "merra2", all(max_abs_err_dh < 1e-6)])
  cat("Validation passed.\n")
}

keep_later <- function(dt) {
  dt <- dt[date_time >= as.POSIXct(sprintf("%d-01-01", min(LATER_YEARS)), tz = "UTC") &
             date_time < as.POSIXct(sprintf("%d-01-02", max(LATER_YEARS) + 1), tz = "UTC")]
  stopifnot(uniqueN(dt[, .(region, sf_id)]) == 31, !anyNA(dt),
            dt[, all(diff(as.numeric(date_time)) == 3600), by = .(region, sf_id)]$V1)   # no gaps
  dt
}
save_later <- function(dt, product) {
  saveRDS(dt, later_weather(product))
  cat(sprintf("  %d BA-hours, %s to %s -> %s\n", nrow(dt), format(min(dt$date_time)), format(max(dt$date_time)), later_weather(product)))
}

if ("narr" %in% steps) {
  cat("\n=== NARR, later period ===\n")
  # The year before the period is included so that its start is in the interior of the spline
  save_later(keep_later(build_narr_ba((min(LATER_YEARS) - 1):max(LATER_YEARS))), "narr")
}

if ("era5" %in% steps) {
  cat("\n=== ERA5-Land, later period ===\n")
  f <- era5_later()
  cat(sprintf("  %d monthly files\n", length(f)))
  stopifnot(length(f) == 12 * length(LATER_YEARS))
  save_later(keep_later(build_era5_ba(f, era5_weights(f[1]))), "era5")
}

if ("merra2" %in% steps) {
  cat("\n=== MERRA2, later period ===\n")
  f <- merra2_files("merra2")
  cat(sprintf("  %d daily files\n", length(f)))
  save_later(keep_later(build_merra2_ba(f)), "merra2")
}
