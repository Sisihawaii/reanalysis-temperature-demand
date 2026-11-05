# narr_timing_rawcheck.R
# Cross-check of the NARR time correction (01_load_data.R) against a raw NARR file.
# Not part of run_all.sh: it needs a raw NOAA PSL file air.2m.2016.nc (path as the first
# argument; https://downloads.psl.noaa.gov/Datasets/NARR/monolevel/) and the request-only
# cell-level file data/cells/narr_temp_by_cell.RDS.
#
# For a random sample of grid cells, the archived hourly series is compared with the raw
# 3-hourly analyses of 2016-01-01 (00, 03, 06, 09 UTC). Each archived cell should equal exactly
# one raw grid cell's four analyses when its time stamps are taken one hour later (01, 04, 07,
# 10 UTC), and none at the analysis times themselves.
# Writes output/tables/narr_timing_rawcheck.csv.
#
# Usage: Rscript code/audit/narr_timing_rawcheck.R /path/to/air.2m.2016.nc
# ============================================================

# Locate code/ whether this file is source()d or run with Rscript (any working directory)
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
library(ncdf4)

raw_file <- commandArgs(TRUE)[1]
stopifnot(!is.na(raw_file), file.exists(raw_file))
TOL <- 1e-4      # degC
N_CELLS <- 25

# Raw analyses: the first four time steps of 2016 (time in hours since 1800-01-01)
nc <- nc_open(raw_file)
stopifnot(grepl("^hours since 1800-1-1", ncatt_get(nc, "time", "units")$value))
t_raw <- as.POSIXct("1800-01-01", tz = "UTC") + ncvar_get(nc, "time", start = 1, count = 4) * 3600
air <- ncvar_get(nc, "air", start = c(1, 1, 1), count = c(-1, -1, 4)) - 273.15   # x by y by time, degC
nc_close(nc)
stopifnot(identical(format(t_raw, "%Y-%m-%d %H", tz = "UTC"),
                    c("2016-01-01 00", "2016-01-01 03", "2016-01-01 06", "2016-01-01 09")))
raw <- matrix(air, ncol = 4)   # one row per raw grid cell (x varies fastest)

# Archived cell-level series at the analysis times and one hour later
cells <- readRDS(CELL_FILES$narr_temp)
set.seed(20161)
sample_cells <- sort(sample(unique(cells$cell), N_CELLS))
arch <- cells[cell %in% sample_cells & date_time %in% c(t_raw, t_raw + 3600)]
rm(cells); invisible(gc())

matches <- function(v) which(rowSums(abs(sweep(raw, 2, v))) < 4 * TOL & apply(abs(sweep(raw, 2, v)), 1, max) < TOL)
res <- rbindlist(lapply(sample_cells, function(cl) {
  a <- arch[cell == cl]
  at_analysis <- a[match(t_raw, date_time), value]          # archived values stamped 00, 03, 06, 09 UTC
  one_later   <- a[match(t_raw + 3600, date_time), value]   # archived values stamped 01, 04, 07, 10 UTC
  m_later <- matches(one_later); m_same <- matches(at_analysis)
  # NARR values are quantized in steps of 1/16 K, so some raw grid cells share identical values
  # at all four times and a cell can match more than one raw grid cell; the first match is reported
  data.table(cell = cl,
             raw_matches_stamps_one_hour_later = length(m_later),
             raw_matches_stamps_at_analysis_time = length(m_same),
             raw_x = if (length(m_later)) (m_later[1] - 1) %% nrow(air) + 1 else NA_integer_,
             raw_y = if (length(m_later)) (m_later[1] - 1) %/% nrow(air) + 1 else NA_integer_,
             max_abs_diff_degC = if (length(m_later)) max(abs(raw[m_later[1], ] - one_later)) else NA_real_)
}))
print(res)
cat(sprintf("\n%d of %d sampled cells equal a raw grid cell's analyses exactly when stamped one hour after the analysis time (%d of them a single raw grid cell); %d match any raw grid cell at the analysis time itself.\n",
            sum(res$raw_matches_stamps_one_hour_later > 0), nrow(res), sum(res$raw_matches_stamps_one_hour_later == 1),
            sum(res$raw_matches_stamps_at_analysis_time > 0)))
fwrite(res, file.path(TABLE_DIR, "narr_timing_rawcheck.csv"))
