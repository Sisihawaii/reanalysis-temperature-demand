# 2_build_demand.R
# Later-period inputs, step 2: hourly demand of the 31 consolidated regions for 2019-2020.
#
# Sums the cleaned EIA-930 demand of Ruggles et al. (2020) over the constituent balancing
# authorities of each region, as code/preprocessing/2_demand/ did for 2016-2018, from the later
# releases of the same data set (downloaded by 1_download_public.sh):
#   2019-01-01 to 2020-07-01  release_2020_Oct (v1.2; the method of the paper's release)
#   2020-07-02 to 2020-12-31  release_2025_Jan_include_subregions (v1.4; seven large BAs are
#                             cleaned by subregion and summed here)
# Checks: (1) the same code applied to release_2019_Oct reproduces the demand of the analysis
# sample exactly, otherwise the script stops; (2) the releases are compared where they overlap;
# (3) the constituent balancing authorities each release provides are listed, release_2020_Oct
# must provide the footprint of the analysis sample, and any constituent that a later release
# drops or reports as zero is recorded (release_2025_Jan omits NSB, a constituent of East BA 13).
# Reads output/all_data_aligned.RDS (01b) and output/tables/ba_mapping.csv (00b).
# Writes data/later_period/demand_later.RDS, output/tables/later_demand_release_checks.csv and
# output/tables/later_demand_constituents.csv.
# Run by hand (not by run_all.sh): Rscript code/later_period/2_build_demand.R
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

# Releases of the cleaned EIA-930 demand, as unpacked by 1_download_public.sh
V12 <- file.path(LATER_RAW_DIR, "demand", "v1.2", "truggles-EIA_Cleaned_Hourly_Electricity_Demand_Data-70708f9", "data")
V14 <- file.path(LATER_RAW_DIR, "demand", "v1.4", "truggles-EIA_Cleaned_Hourly_Electricity_Demand_Data-5c959df", "data")
DEMAND_RELEASES <- list(
  r2019 = file.path(V12, "release_2019_Oct", "balancing_authorities"),
  r2020 = file.path(V12, "release_2020_Oct", "balancing_authorities"),
  r2025 = file.path(V14, "release_2025_Jan_include_subregions", "subregions_and_balancing_authorities"))
stopifnot(dir.exists(unlist(DEMAND_RELEASES)))

# Constituent BAs of each consolidated region (00b_ba_mapping.R); ERCOT is the single BA ERCO
ba_map <- fread(file.path(TABLE_DIR, "ba_mapping.csv"))
ba_map <- ba_map[, .(ba = trimws(unlist(strsplit(ba_codes, ",")))), by = .(region = tolower(IC), sf_id)]
ba_map <- rbind(ba_map, data.table(region = "ercot", sf_id = 1L, ba = "ERCO"))

# Cleaned demand of one release, summed to the consolidated regions. Subregion files
# (BA-SUBREGION.csv) count toward their BA. Returns the region series and the BAs found.
read_release <- function(dir) {
  files <- list.files(dir, pattern = "\\.csv$", full.names = TRUE)
  x <- rbindlist(lapply(files, function(f) {
    d <- fread(f, select = c("date_time", "cleaned demand (MW)"), col.names = c("date_time", "value"))
    d[, ba := sub("-.*$", "", sub("\\.csv$", "", basename(f)))]
    d
  }))
  if (!inherits(x$date_time, "POSIXct")) x[, date_time := as.POSIXct(date_time, format = "%Y-%m-%d %H:%M:%S", tz = "UTC")]
  attr(x$date_time, "tzone") <- "UTC"
  stopifnot(!anyNA(x$date_time), !anyNA(x$value))
  ba <- x[, .(value = sum(value), n_parts = .N), by = .(ba, date_time)]
  stopifnot(ba[, uniqueN(n_parts), by = ba][, all(V1 == 1)])   # every subregion present in every hour
  out <- ba[ba_map, on = "ba", nomatch = 0][, .(demand = sum(value), n_ba = .N), by = .(region, sf_id, date_time)]
  setkey(out, region, sf_id, date_time)
  # per constituent: coverage, mean demand and the share of hours reported as zero
  stats <- ba[, .(hours = .N, first_hour = min(date_time), last_hour = max(date_time), mean_mw = mean(value),
                  share_zero = mean(value <= 0)), by = ba]
  list(demand = out, bas = sort(unique(ba$ba)), stats = stats)
}

rel <- lapply(DEMAND_RELEASES, read_release)
for (nm in names(rel)) cat(sprintf("%s: %d BAs with cleaned demand, %s to %s; constituents without a file: %s\n", nm,
  length(rel[[nm]]$bas), format(min(rel[[nm]]$demand$date_time), "%Y-%m-%d %H:%M"),
  format(max(rel[[nm]]$demand$date_time), "%Y-%m-%d %H:%M"),
  paste(setdiff(ba_map$ba, rel[[nm]]$bas), collapse = " ")))

# --- Check 3: constituents by release (the demand footprint of each region) ---
constituents <- rbindlist(lapply(names(rel), function(nm) {
  m <- merge(ba_map, rel[[nm]]$stats, by = "ba", all.x = TRUE)
  m[, `:=`(release = nm, present = !is.na(hours))]
  m[, .(release, region, sf_id, ba, present, hours, first_hour, last_hour, mean_mw, share_zero)]
}))
setorder(constituents, release, region, sf_id, ba)
fwrite(constituents, file.path(TABLE_DIR, "later_demand_constituents.csv"))
footprint <- function(nm) constituents[release == nm & present, sort(ba)]
stopifnot(identical(footprint("r2019"), footprint("r2020")))   # the later release provides the sample's footprint
missing_2025 <- setdiff(footprint("r2019"), footprint("r2025"))
zero_2025 <- constituents[release == "r2025" & present & share_zero > 0.5, ba]
cat(sprintf("\nCheck 3: release_2020_Oct provides all %d constituents of the analysis sample; release_2025_Jan omits %s and reports mostly zero demand for %s\n",
            length(footprint("r2019")), if (length(missing_2025)) paste(missing_2025, collapse = " ") else "none",
            if (length(zero_2025)) paste(zero_2025, collapse = " ") else "none"))
for (b in missing_2025) print(constituents[ba == b, .(release, region, sf_id, ba, present, hours, mean_mw = round(mean_mw, 1), share_zero)])

# --- Check 1: release_2019_Oct reproduces the demand of the analysis sample ---
ALL_DATA <- readRDS(file.path(OUT_DIR, "all_data_aligned.RDS"))
sample_demand <- rbindlist(lapply(names(ALL_DATA), function(reg)
  ALL_DATA[[reg]]$era5[, .(region = reg, sf_id = as.integer(sf_id), date_time, demand_sample = demand)]))
chk1 <- merge(sample_demand, rel$r2019$demand, by = c("region", "sf_id", "date_time"), all.x = TRUE)
cat(sprintf("\nCheck 1: %d of %d sample BA-hours found in release_2019_Oct; max |difference| = %.3g MW\n",
            sum(!is.na(chk1$demand)), nrow(chk1), max(abs(chk1$demand - chk1$demand_sample), na.rm = TRUE)))
stopifnot(!anyNA(chk1$demand), max(abs(chk1$demand - chk1$demand_sample)) < 1e-6)

# --- Check 2: agreement between releases where they overlap ---
overlap <- function(a, b, label, from, to) {
  m <- merge(rel[[a]]$demand, rel[[b]]$demand, by = c("region", "sf_id", "date_time"), suffixes = c("_a", "_b"))
  m <- m[date_time >= as.POSIXct(from, tz = "UTC") & date_time < as.POSIXct(to, tz = "UTC")]
  m[, .(comparison = label, hours = .N, mean_a = mean(demand_a), ratio_of_means = mean(demand_b) / mean(demand_a),
        share_hours_differing = mean(abs(demand_b - demand_a) > 1e-6),
        rmse_log = sqrt(mean((log(demand_b) - log(demand_a))^2)),
        max_abs_log = max(abs(log(demand_b) - log(demand_a)))), by = .(region, sf_id)]
}
checks <- rbind(
  overlap("r2019", "r2020", "2016-2018: release_2019_Oct vs release_2020_Oct", "2016-01-01", "2019-01-01"),
  overlap("r2019", "r2020", "2019 H1: release_2019_Oct vs release_2020_Oct", "2019-01-01", "2019-07-01"),
  overlap("r2020", "r2025", "2020 H1: release_2020_Oct vs release_2025_Jan (subregions)", "2020-01-01", "2020-07-01"))
fwrite(checks, file.path(TABLE_DIR, "later_demand_release_checks.csv"))
cat("\nCheck 2: agreement between releases (by region; worst cases per comparison)\n")
print(checks[, .(regions = .N, min_ratio = min(ratio_of_means), max_ratio = max(ratio_of_means),
                 max_share_differing = max(share_hours_differing), max_rmse_log = max(rmse_log),
                 max_abs_log = max(max_abs_log)), by = comparison])

# --- Later-period demand ---
SWITCH <- as.POSIXct("2020-07-02", tz = "UTC")   # release_2020_Oct ends 2020-07-01 23:00 UTC
later <- rbind(
  rel$r2020$demand[date_time >= as.POSIXct("2019-01-01", tz = "UTC") & date_time < SWITCH][, source := "release_2020_Oct"],
  rel$r2025$demand[date_time >= SWITCH & date_time < as.POSIXct("2021-01-02", tz = "UTC")][, source := "release_2025_Jan"])
setkey(later, region, sf_id, date_time)
stopifnot(!anyDuplicated(later[, .(region, sf_id, date_time)]), all(later$demand > 0), uniqueN(later[, .(region, sf_id)]) == 31)
print(later[, .(hours = .N, n_ba_min = min(n_ba), n_ba_max = max(n_ba), mean_MW = round(mean(demand))), by = .(region, sf_id, source)])
dir.create(LATER_DIR, recursive = TRUE, showWarnings = FALSE)
saveRDS(later, LATER_FILES$demand)
cat(sprintf("\nSaved %d BA-hours to %s\n", nrow(later), LATER_FILES$demand))
